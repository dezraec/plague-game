## Placeholder chiptune audio. No asset files required: every blip is generated
## as a short square/saw/sine wave at runtime and cached. Drop real .ogg/.wav
## files into assets/audio/ later and swap _play() for a stream lookup.
extends Node

const MIX_RATE := 22050

var enabled := true

var _players: Array = []
var _next_player := 0
var _cache: Dictionary = {}


func _ready() -> void:
	# A small pool of players so overlapping sounds don't cut each other off.
	for i in 6:
		var p := AudioStreamPlayer.new()
		p.bus = "Master"
		p.volume_db = -9.0
		add_child(p)
		_players.append(p)


## Basic UI blip. kind = "square" | "saw" | "sine"
func blip(freq := 440.0, duration := 0.06, kind := "square", gain := 1.0) -> void:
	if not enabled:
		return
	_play(_tone(freq, duration, kind), gain)


## Small rising arpeggio for taking an upgrade or hitting a milestone.
func fanfare() -> void:
	_blip_sequence([392.0, 523.25, 659.25], 0.07, "square")


## Descending tones for game over.
func jingle_down() -> void:
	_blip_sequence([349.23, 293.66, 220.0, 164.81], 0.14, "saw")


## A slightly unsettling two-note sting for bad news.
func sting() -> void:
	_blip_sequence([146.83, 138.59], 0.18, "saw")


func click() -> void:
	blip(520.0, 0.04, "square", 0.7)


## Tiny tick used when a stat chip floats off. Quiet on purpose -- these can
## fire several times in a row.
func pop() -> void:
	blip(1320.0, 0.035, "sine", 0.45)


## Two bright notes: milestone reached.
func coin() -> void:
	_blip_sequence([987.77, 1318.51], 0.055, "square")


## Rising five-note run for an evolution tier-up.
func tier_up() -> void:
	_blip_sequence([392.0, 523.25, 659.25, 783.99, 1046.5], 0.075, "square")


## Three flat, official notes: the cure effort moved to a new phase.
func alarm() -> void:
	_blip_sequence([466.16, 349.23, 466.16], 0.11, "saw")


## Low soft thud for a gamble that went badly.
func thud() -> void:
	blip(110.0, 0.16, "sine", 1.3)


## Filtered noise swell: the sound of something spreading along a route.
func whoosh() -> void:
	if not enabled:
		return
	var dur := 0.22
	var samples := int(MIX_RATE * dur)
	var data := PackedByteArray()
	data.resize(samples * 2)
	var prev := 0.0
	for i in range(samples):
		var t := float(i) / float(samples)
		var env := sin(PI * t)
		prev = lerpf(prev, randf() * 2.0 - 1.0, 0.28)
		var v := int(clampf(prev * env * 0.34 * 32767.0, -32767.0, 32767.0))
		data.encode_s16(i * 2, v)
	_play(_wrap(data, MIX_RATE), 1.0)


func _blip_sequence(freqs: Array, step: float, kind: String) -> void:
	if not enabled:
		return
	# Play the sequence on its own generated stream so timing is sample-accurate.
	var total := step * float(freqs.size())
	var samples := int(MIX_RATE * total)
	var data := PackedByteArray()
	data.resize(samples * 2)
	var per := int(MIX_RATE * step)
	for n in range(freqs.size()):
		var f := float(freqs[n])
		for i in range(per):
			var idx := n * per + i
			if idx >= samples:
				break
			var t := float(i) / float(MIX_RATE)
			var env := 1.0 - float(i) / float(per)
			var phase := fmod(t * f, 1.0)
			var s := 0.0
			if kind == "square":
				s = 1.0 if phase < 0.5 else -1.0
			else:
				s = phase * 2.0 - 1.0
			var v := int(clampf(s * env * 0.30 * 32767.0, -32767.0, 32767.0))
			data.encode_s16(idx * 2, v)
	_play(_wrap(data, MIX_RATE), 1.0)


func _tone(freq: float, duration: float, kind: String) -> AudioStreamWAV:
	var key := "%s|%d|%d" % [kind, int(freq), int(duration * 1000.0)]
	if _cache.has(key):
		return _cache[key]

	var samples := maxi(1, int(MIX_RATE * duration))
	var data := PackedByteArray()
	data.resize(samples * 2)
	for i in range(samples):
		var t := float(i) / float(MIX_RATE)
		var env := 1.0 - (float(i) / float(samples)) * 0.85
		var phase := fmod(t * freq, 1.0)
		var s := 0.0
		match kind:
			"square": s = 1.0 if phase < 0.5 else -1.0
			"saw": s = phase * 2.0 - 1.0
			_: s = sin(phase * TAU)
		var v := int(clampf(s * env * 0.32 * 32767.0, -32767.0, 32767.0))
		data.encode_s16(i * 2, v)

	var w := _wrap(data, MIX_RATE)
	_cache[key] = w
	return w


func _wrap(data: PackedByteArray, rate: int) -> AudioStreamWAV:
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.stereo = false
	w.data = data
	return w


func _play(stream: AudioStream, gain: float) -> void:
	if _players.is_empty() or stream == null:
		return
	var p: AudioStreamPlayer = _players[_next_player]
	_next_player = (_next_player + 1) % _players.size()
	p.stream = stream
	p.volume_db = -9.0 + 6.0 * clampf(gain, 0.0, 2.0)
	p.play()
