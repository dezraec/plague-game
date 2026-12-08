#!/usr/bin/env python3
"""Render a Markdown summary into a clean, printable PDF with no dependencies.

Why hand-rolled: the machine has no reportlab / wkhtmltopdf / LaTeX, and this
only needs to handle the small subset of Markdown used by the build summary
(headings, paragraphs, bullet + numbered lists, blockquotes, fenced code,
pipe tables, bold / italic / inline-code spans).

Usage:
    python make_summary_pdf.py <input.md> <output.pdf>

The PDF uses the standard-14 Helvetica family, so nothing is embedded and the
file stays tiny. Text wrapping uses an approximate Helvetica metrics table,
which is accurate enough for prose at these sizes.
"""

import re
import sys

# --------------------------------------------------------------------------
# Font metrics (Helvetica, units per 1000 em). Bold is approximated from
# regular plus a small widening factor -- fine for headings and short labels.
# --------------------------------------------------------------------------

W = {}
for c in "0123456789":
    W[c] = 556
for c, v in zip("abcdefghijklmnopqrstuvwxyz",
                [556, 556, 500, 556, 556, 278, 556, 556, 222, 222, 500, 222, 833,
                 556, 556, 556, 556, 333, 500, 278, 556, 500, 722, 500, 500, 500]):
    W[c] = v
for c, v in zip("ABCDEFGHIJKLMNOPQRSTUVWXYZ",
                [667, 667, 722, 722, 667, 611, 778, 722, 278, 500, 667, 556, 833,
                 722, 778, 667, 778, 722, 667, 611, 722, 667, 944, 667, 667, 611]):
    W[c] = v
for c, v in zip(" !\"#$%&'()*+,-./:;<=>?@[\\]^_`{|}~",
                [278, 278, 355, 556, 556, 889, 667, 191, 333, 333, 389, 584, 278,
                 333, 278, 278, 278, 278, 278, 584, 584, 584, 556, 1015, 278, 278,
                 278, 469, 556, 333, 334, 260, 334, 584]):
    W[c] = v

FONTS = {
    "F1": ("Helvetica", 1.00),
    "F2": ("Helvetica-Bold", 1.06),
    "F3": ("Courier", 1.00),
    "F4": ("Helvetica-Oblique", 1.00),
}

TRANSLIT = {
    "—": "--", "–": "-", "×": "x", "·": "-", "→": "->",
    "≥": ">=", "≤": "<=", "’": "'", "‘": "'", "“": '"',
    "”": '"', "•": "-", "…": "...", "≈": "~", "²": "2",
    "—": "--", " ": " ",
}


def ascii_only(s):
    for k, v in TRANSLIT.items():
        s = s.replace(k, v)
    return "".join(ch if 32 <= ord(ch) < 127 else "?" for ch in s)


def text_width(s, font, size):
    factor = FONTS[font][1]
    total = 0.0
    for ch in s:
        total += W.get(ch, 500)
    return total / 1000.0 * size * factor


def pdf_escape(s):
    return s.replace("\\", r"\\").replace("(", r"\(").replace(")", r"\)")


# --------------------------------------------------------------------------
# Markdown parsing -> block list
# --------------------------------------------------------------------------

def parse_markdown(md):
    blocks = []
    lines = md.replace("\r\n", "\n").split("\n")
    i = 0
    n = len(lines)

    while i < n:
        raw = lines[i]
        line = raw.rstrip()

        if line.strip() == "":
            i += 1
            continue

        if line.lstrip().startswith("```"):
            i += 1
            buf = []
            while i < n and not lines[i].lstrip().startswith("```"):
                buf.append(lines[i])
                i += 1
            i += 1
            blocks.append(("code", buf))
            continue

        if line.startswith("### "):
            blocks.append(("h3", line[4:].strip()))
            i += 1
            continue
        if line.startswith("## "):
            blocks.append(("h2", line[3:].strip()))
            i += 1
            continue
        if line.startswith("# "):
            blocks.append(("h1", line[2:].strip()))
            i += 1
            continue

        if line.strip() == "---":
            blocks.append(("rule", ""))
            i += 1
            continue

        if line.startswith(">"):
            buf = []
            while i < n and lines[i].startswith(">"):
                buf.append(lines[i].lstrip(">").strip())
                i += 1
            blocks.append(("quote", " ".join(x for x in buf if x)))
            continue

        if line.strip().startswith("|"):
            rows = []
            while i < n and lines[i].strip().startswith("|"):
                cells = [c.strip() for c in lines[i].strip().strip("|").split("|")]
                if not all(c and set(c) <= set("-: ") for c in cells):
                    rows.append(cells)
                i += 1
            if rows:
                blocks.append(("table", rows))
            continue

        m = re.match(r"^(\s*)([-*]|\d+\.)\s+(.*)$", raw)
        if m:
            ordered = m.group(2)[0].isdigit()
            items = []
            while i < n:
                m2 = re.match(r"^(\s*)([-*]|\d+\.)\s+(.*)$", lines[i])
                if m2 and m2.group(2)[0].isdigit() == ordered:
                    items.append(m2.group(3).strip())
                    i += 1
                elif lines[i].startswith("   ") and lines[i].strip() and items:
                    items[-1] += " " + lines[i].strip()
                    i += 1
                else:
                    break
            blocks.append(("olist" if ordered else "ulist", items))
            continue

        # paragraph: gather until a blank line or a new block marker
        buf = [line.strip()]
        i += 1
        while i < n:
            nxt = lines[i]
            if nxt.strip() == "":
                break
            if re.match(r"^(#{1,4} |```|>\s|\||- |\* |\d+\. )", nxt) or nxt.strip() == "---":
                break
            buf.append(nxt.strip())
            i += 1
        blocks.append(("para", " ".join(buf)))

    return blocks


# --------------------------------------------------------------------------
# Inline spans -> (font, text, size) runs
# --------------------------------------------------------------------------

INLINE_RE = re.compile(r"(\*\*[^*]+\*\*|`[^`]+`|\*[^*\s][^*]*\*)")


def inline_runs(text, size, base="F1"):
    text = ascii_only(text)
    runs = []
    pos = 0
    for m in INLINE_RE.finditer(text):
        if m.start() > pos:
            runs.append((base, text[pos:m.start()], size))
        tok = m.group(0)
        if tok.startswith("**"):
            runs.append(("F2", tok[2:-2], size))
        elif tok.startswith("`"):
            runs.append(("F3", tok[1:-1], size - 0.5))
        else:
            runs.append(("F4", tok[1:-1], size))
        pos = m.end()
    if pos < len(text):
        runs.append((base, text[pos:], size))
    return [r for r in runs if r[1]]


def wrap_runs(runs, max_width):
    """Greedy word wrap over mixed-font runs. Returns list of run-lists."""
    tokens = []
    for font, text, size in runs:
        for piece in re.split(r"(\s+)", text):
            if piece:
                tokens.append((font, piece, size))

    lines = []
    current = []
    width = 0.0
    for font, piece, size in tokens:
        w = text_width(piece, font, size)
        if piece.isspace():
            if current:
                current.append((font, piece, size))
                width += w
            continue
        if current and width + w > max_width:
            while current and current[-1][1].isspace():
                width -= text_width(current[-1][1], current[-1][0], current[-1][2])
                current.pop()
            lines.append(current)
            current = [(font, piece, size)]
            width = w
        else:
            current.append((font, piece, size))
            width += w
    if current:
        while current and current[-1][1].isspace():
            current.pop()
        if current:
            lines.append(current)
    return lines


# --------------------------------------------------------------------------
# PDF renderer
# --------------------------------------------------------------------------

PAGE_W, PAGE_H = 612.0, 792.0
MARGIN_L, MARGIN_R, MARGIN_T, MARGIN_B = 54.0, 54.0, 54.0, 54.0
CONTENT_W = PAGE_W - MARGIN_L - MARGIN_R

BODY = 9.5
LEADING = 12.6


def gray(v):
    return "%.3f g" % v


class Renderer:
    def __init__(self, title):
        self.title = ascii_only(title)
        self.pages = []
        self.ops = []
        self.y = PAGE_H - MARGIN_T
        self.page_index = 1

    # -- page plumbing -----------------------------------------------------
    def new_page(self):
        self._finish_page()
        self.page_index += 1
        self.ops = []
        self.y = PAGE_H - MARGIN_T
        self._draw_header()

    def _draw_header(self):
        self.ops.append("q 0.75 G 0.6 w")
        self.ops.append("1 w %.2f %.2f m %.2f %.2f l S" % (
            MARGIN_L, PAGE_H - MARGIN_T + 18, PAGE_W - MARGIN_R, PAGE_H - MARGIN_T + 18))
        self.ops.append("Q")
        self._text_line([("F1", self.title, 7.5)], MARGIN_L,
                        PAGE_H - MARGIN_T + 24, 0.55)

    def _finish_page(self):
        if not self.ops:
            return
        # footer
        label = "%d" % self.page_index
        w = text_width(label, "F1", 7.5)
        self._text_line([("F1", label, 7.5)], (PAGE_W - w) / 2.0, MARGIN_B - 18, 0.55)
        self.pages.append("\n".join(self.ops))
        self.ops = []

    def _text_line(self, runs, x, y, shade=0.0):
        if not runs:
            return
        parts = ["BT"]
        if shade > 0.0:
            parts.append(gray(shade))
        parts.append("1 0 0 1 %.2f %.2f Tm" % (x, y))
        last = None
        for font, text, size in runs:
            key = (font, size)
            if key != last:
                parts.append("/%s %.2f Tf" % (font, size))
                last = key
            parts.append("(%s) Tj" % pdf_escape(text))
        parts.append("ET")
        self.ops.append(" ".join(parts))

    def ensure(self, height):
        if self.y - height < MARGIN_B:
            self.new_page()

    # -- blocks ------------------------------------------------------------
    def h1(self, text):
        self.ensure(46)
        self.y -= 6
        runs = inline_runs(text, 19, "F2")
        for line in wrap_runs(runs, CONTENT_W):
            self.ensure(24)
            self._text_line(line, MARGIN_L, self.y)
            self.y -= 23
        self.y -= 6

    def h2(self, text):
        self.ensure(34)
        self.y -= 10
        runs = inline_runs(text, 12.5, "F2")
        self.ensure(18)
        self._text_line(runs, MARGIN_L, self.y)
        self.y -= 16
        self.ops.append("q 0.8 G 0.8 w %.2f %.2f m %.2f %.2f l S Q" % (
            MARGIN_L, self.y + 2, PAGE_W - MARGIN_R, self.y + 2))
        self.y -= 6

    def h3(self, text):
        self.ensure(26)
        self.y -= 7
        self._text_line(inline_runs(text, 10, "F2"), MARGIN_L, self.y)
        self.y -= 13

    def para(self, text):
        for line in wrap_runs(inline_runs(text, BODY), CONTENT_W):
            self.ensure(LEADING)
            self._text_line(line, MARGIN_L, self.y)
            self.y -= LEADING
        self.y -= 4

    def quote(self, text):
        runs = inline_runs(text, BODY)
        lines = wrap_runs(runs, CONTENT_W - 14)
        self.ensure(LEADING * len(lines) + 8)
        start_y = self.y
        for line in lines:
            self.ensure(LEADING)
            self._text_line(line, MARGIN_L + 10, self.y, 0.25)
            self.y -= LEADING
        self.ops.append("q 0.7 G 1.5 w %.2f %.2f m %.2f %.2f l S Q" % (
            MARGIN_L + 2, start_y + 3, MARGIN_L + 2, self.y + LEADING - 4))
        self.y -= 6

    def list_block(self, items, ordered):
        for idx, item in enumerate(items):
            marker = ("%d." % (idx + 1)) if ordered else "-"
            runs = inline_runs(item, BODY)
            lines = wrap_runs(runs, CONTENT_W - 16)
            self.ensure(max(LEADING, LEADING * len(lines)))
            self._text_line([("F2", marker, BODY)], MARGIN_L + 2, self.y)
            for line in lines:
                self.ensure(LEADING)
                self._text_line(line, MARGIN_L + 16, self.y)
                self.y -= LEADING
            self.y -= 2
        self.y -= 4

    def code(self, lines):
        size, lead = 8.2, 10.4
        wrapped = []
        for raw in lines:
            text = ascii_only(raw.rstrip())
            if text == "":
                wrapped.append("")
                continue
            while text_width(text, "F3", size) > CONTENT_W - 12:
                cut = len(text)
                while cut > 0 and text_width(text[:cut], "F3", size) > CONTENT_W - 12:
                    cut -= 1
                wrapped.append(text[:cut])
                text = "  " + text[cut:].lstrip()
            wrapped.append(text)

        # keep short blocks together; split very long ones
        block = []
        for text in wrapped:
            if self.y - lead < MARGIN_B and block:
                self._flush_code(block, size, lead)
                block = []
                self.new_page()
            block.append(text)
            self.y -= lead
        if block:
            self._flush_code(block, size, lead)
        self.y -= 8

    def _flush_code(self, block, size, lead):
        height = lead * len(block) + 6
        top = self.y + lead * len(block) + 3
        self.ops.append("q 0.945 g %.2f %.2f %.2f %.2f re f Q" % (
            MARGIN_L, top - height, CONTENT_W, height))
        y = top - lead
        for text in block:
            if text:
                self._text_line([("F3", text, size)], MARGIN_L + 6, y, 0.1)
            y -= lead

    def table(self, rows):
        if not rows:
            return
        cols = max(len(r) for r in rows)
        size, lead, pad = 8.4, 10.6, 3.0

        natural = [0.0] * cols
        for r in rows:
            for ci in range(cols):
                cell = r[ci] if ci < len(r) else ""
                natural[ci] = max(natural[ci], text_width(ascii_only(cell), "F1", size))
        natural = [min(w, CONTENT_W * 0.55) for w in natural]
        total = sum(natural) or 1.0
        if total > CONTENT_W:
            natural = [w * CONTENT_W / total for w in natural]
        else:
            # give the slack to the last column
            natural[-1] += CONTENT_W - total

        x_positions = []
        x = MARGIN_L
        for w in natural:
            x_positions.append(x)
            x += w

        for ri, row in enumerate(rows):
            cells = []
            for ci in range(cols):
                text = row[ci] if ci < len(row) else ""
                font = "F2" if ri == 0 else "F1"
                lines = wrap_runs(inline_runs(text, size, font), natural[ci] - 2 * pad)
                cells.append(lines or [[]])
            row_lines = max(len(c) for c in cells)
            height = lead * row_lines + 2 * pad
            self.ensure(height + 4)
            if ri == 0:
                self.ops.append("q 0.93 g %.2f %.2f %.2f %.2f re f Q" % (
                    MARGIN_L, self.y - height + lead * 0.72, CONTENT_W, height))
            y = self.y
            for ci, cell_lines in enumerate(cells):
                yy = y
                for line in cell_lines:
                    self._text_line(line, x_positions[ci] + pad, yy)
                    yy -= lead
            self.y -= height
            if ri == 0:
                self.ops.append("q 0.7 G 0.8 w %.2f %.2f m %.2f %.2f l S Q" % (
                    MARGIN_L, self.y + lead * 0.4, PAGE_W - MARGIN_R, self.y + lead * 0.4))
            else:
                self.ops.append("q 0.9 G 0.4 w %.2f %.2f m %.2f %.2f l S Q" % (
                    MARGIN_L, self.y + lead * 0.35, PAGE_W - MARGIN_R, self.y + lead * 0.35))
        self.y -= 8

    def rule(self):
        self.ensure(14)
        self.y -= 6
        self.ops.append("q 0.82 G 0.8 w %.2f %.2f m %.2f %.2f l S Q" % (
            MARGIN_L, self.y, PAGE_W - MARGIN_R, self.y))
        self.y -= 8

    # -- output ------------------------------------------------------------
    def build(self):
        if self.ops:
            self._finish_page()

        n_pages = len(self.pages)
        # Object numbering: 1 catalog, 2 pages, 3-6 fonts, pages from 10.
        # (Page objects take two ids each: page + content stream.)
        first_page_obj = 10
        page_obj_ids = []
        for i in range(n_pages):
            page_obj_ids.append(first_page_obj + i * 2)

        objs = {}
        objs[1] = "<< /Type /Catalog /Pages 2 0 R >>"
        kids = " ".join("%d 0 R" % pid for pid in page_obj_ids)
        objs[2] = "<< /Type /Pages /Count %d /Kids [%s] >>" % (n_pages, kids)
        objs[3] = "<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica /Encoding /WinAnsiEncoding >>"
        objs[4] = "<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica-Bold /Encoding /WinAnsiEncoding >>"
        objs[5] = "<< /Type /Font /Subtype /Type1 /BaseFont /Courier /Encoding /WinAnsiEncoding >>"
        objs[6] = "<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica-Oblique /Encoding /WinAnsiEncoding >>"

        for i, content in enumerate(self.pages):
            pid = page_obj_ids[i]
            cid = pid + 1
            stream = content
            objs[cid] = "<< /Length %d >>\nstream\n%s\nendstream" % (
                len(stream.encode("latin-1")), stream)
            objs[pid] = ("<< /Type /Page /Parent 2 0 R /MediaBox [0 0 %.0f %.0f] "
                         "/Resources << /Font << /F1 3 0 R /F2 4 0 R /F3 5 0 R /F4 6 0 R >> >> "
                         "/Contents %d 0 R >>" % (PAGE_W, PAGE_H, cid))

        max_id = max(objs)
        out = bytearray(b"%PDF-1.4\n%\xe2\xe3\xcf\xd3\n")
        offsets = {}
        for oid in sorted(objs):
            offsets[oid] = len(out)
            out += ("%d 0 obj\n" % oid).encode("latin-1")
            out += objs[oid].encode("latin-1")
            out += b"\nendobj\n"

        xref_pos = len(out)
        out += ("xref\n0 %d\n" % (max_id + 1)).encode("latin-1")
        out += b"0000000000 65535 f \n"
        for oid in range(1, max_id + 1):
            if oid in offsets:
                out += ("%010d 00000 n \n" % offsets[oid]).encode("latin-1")
            else:
                out += b"0000000000 65535 f \n"
        out += ("trailer\n<< /Size %d /Root 1 0 R >>\nstartxref\n%d\n%%%%EOF\n"
                % (max_id + 1, xref_pos)).encode("latin-1")
        return bytes(out)


# --------------------------------------------------------------------------

def main():
    if len(sys.argv) < 3:
        print("usage: make_summary_pdf.py <input.md> <output.pdf>")
        return 1

    with open(sys.argv[1], "r", encoding="utf-8") as fh:
        md = fh.read()

    blocks = parse_markdown(md)
    title = next((b[1] for b in blocks if b[0] == "h1"), "Summary")

    r = Renderer(title)
    for kind, payload in blocks:
        if kind == "h1":
            r.h1(payload)
        elif kind == "h2":
            r.h2(payload)
        elif kind == "h3":
            r.h3(payload)
        elif kind == "para":
            r.para(payload)
        elif kind == "quote":
            r.quote(payload)
        elif kind == "code":
            r.code(payload)
        elif kind == "table":
            r.table(payload)
        elif kind in ("ulist", "olist"):
            r.list_block(payload, kind == "olist")
        elif kind == "rule":
            r.rule()

    data = r.build()
    with open(sys.argv[2], "wb") as fh:
        fh.write(data)
    print("wrote %s (%d pages, %d bytes)" % (sys.argv[2], len(r.pages), len(data)))
    return 0


if __name__ == "__main__":
    sys.exit(main())
