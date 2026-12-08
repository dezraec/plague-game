## Small number/string formatting helpers shared by the sim and the UI.
## Kept stateless and static so headless runs can use it too.
class_name Fmt
extends RefCounted

const UNITS := [
	{ "t": 1.0e12, "s": "T" },
	{ "t": 1.0e9, "s": "B" },
	{ "t": 1.0e6, "s": "M" },
	{ "t": 1.0e3, "s": "K" },
]


## 1234567 -> "1.2M". Keeps map labels and stat bars short.
static func num(v: float) -> String:
	var a := absf(v)
	for u in UNITS:
		var t: float = u["t"]
		if a >= t:
			return "%.1f%s" % [v / t, u["s"]]
	return str(int(round(v)))


## 0.423 -> "42%"
static func pct(v: float, already_percent := false) -> String:
	var p := v if already_percent else v * 100.0
	return "%d%%" % int(round(p))


## Temperature with a degree sign, e.g. "17C".
static func temp(celsius: float) -> String:
	return "%dC" % int(round(celsius))


## Clamp + round an int score so the leaderboard never shows floats.
static func score(v: float) -> String:
	return _with_commas(int(round(v)))


static func _with_commas(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	var count := 0
	for i in range(s.length() - 1, -1, -1):
		out = s[i] + out
		count += 1
		if count % 3 == 0 and i > 0:
			out = "," + out
	return ("-" if n < 0 else "") + out
