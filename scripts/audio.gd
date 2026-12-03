extends Node
## Autoload "Audio": prosta muzyka i efekty dźwiękowe syntetyzowane w kodzie (bez plików).
## Użycie: Audio.play("shoot")   |   klawisz M wycisza/włącza muzykę.

const RATE := 22050
const MUSIC_DB := -15.0
const SFX_DB := -6.0
const VOICES := 8

var _sounds := {}
var _players: Array[AudioStreamPlayer] = []
var _next := 0
var _music: AudioStreamPlayer


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_sounds()
	for i in VOICES:
		var p := AudioStreamPlayer.new()
		p.volume_db = SFX_DB
		add_child(p)
		_players.append(p)
	_music = AudioStreamPlayer.new()
	_music.volume_db = MUSIC_DB
	_music.stream = _build_music()
	add_child(_music)
	_music.play()
	# klik przy każdym naciśniętym przycisku w grze
	get_tree().node_added.connect(_on_node_added)


func play(sound: String, pitch := 1.0) -> void:
	if not _sounds.has(sound):
		return
	var p := _players[_next]
	_next = (_next + 1) % VOICES
	p.stream = _sounds[sound]
	p.pitch_scale = pitch * randf_range(0.97, 1.03)
	p.play()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_M:
		_music.stream_paused = not _music.stream_paused


func _on_node_added(node: Node) -> void:
	if node is BaseButton:
		(node as BaseButton).pressed.connect(play.bind("click"))


# ---------- efekty ----------

func _build_sounds() -> void:
	_sounds["click"] = _wav(_tone(0.04, 900, 700, "square", 0.25))
	_sounds["shoot"] = _wav(_mix(_tone(0.16, 420, 90, "square", 0.35), _tone(0.12, 0, 0, "noise", 0.35)))
	_sounds["cannon"] = _wav(_mix(_tone(0.35, 180, 40, "square", 0.45), _tone(0.3, 0, 0, "noise", 0.5)))
	_sounds["hit"] = _wav(_mix(_tone(0.1, 0, 0, "noise", 0.4), _tone(0.1, 220, 110, "tri", 0.4)))
	_sounds["hurt"] = _wav(_mix(_tone(0.3, 160, 50, "saw", 0.4), _tone(0.2, 0, 0, "noise", 0.35)))
	_sounds["block"] = _wav(_tone(0.14, 600, 950, "tri", 0.5))
	_sounds["roar"] = _wav(_mix(_tone(0.45, 110, 70, "saw", 0.35), _tone(0.45, 0, 0, "noise", 0.2)))
	_sounds["buy"] = _wav(_seq([[988, 0.07], [1319, 0.16]], "square", 0.25))
	_sounds["repair"] = _wav(_seq([[523, 0.06], [659, 0.06], [784, 0.06], [1047, 0.14]], "tri", 0.45))
	_sounds["fork"] = _wav(_seq([[880, 0.12], [660, 0.22]], "sine", 0.45))
	_sounds["win"] = _wav(_seq([[523, 0.1], [659, 0.1], [784, 0.1], [1047, 0.35]], "square", 0.25))
	_sounds["lose"] = _wav(_seq([[392, 0.18], [330, 0.18], [262, 0.18], [196, 0.5]], "square", 0.25))
	# gwizdek pociągu: dwa tony z lekkim vibrato
	var w := _mix(_tone(0.7, 700, 690, "sine", 0.3, false), _tone(0.7, 880, 870, "sine", 0.25, false))
	_sounds["whistle"] = _wav(_mix(w, _tone(0.7, 0, 0, "noise", 0.04, false)))


## Jeden dźwięk: częstotliwość przesuwa się od f0 do f1. decay=false -> płaska obwiednia.
func _tone(dur: float, f0: float, f1: float, wave: String, vol: float, decay := true) -> PackedFloat32Array:
	var n := int(dur * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase := 0.0
	for i in n:
		var t := float(i) / n
		phase = fmod(phase + lerpf(f0, f1, t) / RATE, 1.0)
		var s := 0.0
		match wave:
			"square": s = 1.0 if phase < 0.5 else -1.0
			"tri": s = 4.0 * absf(phase - 0.5) - 1.0
			"saw": s = 2.0 * phase - 1.0
			"sine": s = sin(TAU * phase)
			"noise": s = randf_range(-1.0, 1.0)
		var env := minf(1.0, i / (0.004 * RATE))
		if decay:
			env *= (1.0 - t) * (1.0 - t)
		else:
			env *= minf(1.0, (n - i) / (0.08 * RATE))
		out[i] = s * vol * env
	return out


func _seq(notes: Array, wave: String, vol: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for nt in notes:
		out.append_array(_tone(nt[1], nt[0], nt[0], wave, vol))
	return out


func _mix(a: PackedFloat32Array, b: PackedFloat32Array, offset := 0) -> PackedFloat32Array:
	var out := a.duplicate()
	if out.size() < b.size() + offset:
		out.resize(b.size() + offset)
	for i in b.size():
		out[i + offset] += b[i]
	return out


func _wav(samples: PackedFloat32Array, loop := false) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in samples.size():
		bytes.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = bytes
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = samples.size()
	return w


# ---------- muzyka ----------

## Krótka zapętlona melodia w a-moll (8 taktów, 4/4). Nuty: [MIDI, długość w ósemkach], -1 = pauza.
const MELODY := [
	[69, 2], [72, 2], [76, 2], [74, 1], [72, 1],
	[69, 4], [65, 2], [69, 2],
	[67, 2], [71, 2], [74, 2], [72, 1], [71, 1],
	[64, 4], [68, 2], [71, 2],
	[69, 2], [72, 2], [76, 2], [81, 2],
	[79, 1], [77, 1], [76, 2], [74, 2], [72, 2],
	[71, 2], [74, 2], [67, 2], [71, 2],
	[69, 6], [-1, 2],
]
const BASS := [45, 41, 43, 40, 45, 41, 43, 45]  # pryma akordu na każdy takt
const BPM := 112.0


func _build_music() -> AudioStreamWAV:
	var eighth := 30.0 / BPM
	var bar_len := int(eighth * 8 * RATE)
	var total := bar_len * BASS.size()
	var buf := PackedFloat32Array()
	buf.resize(total)

	var pos := 0
	for nt in MELODY:
		var dur: float = nt[1] * eighth
		if nt[0] >= 0:
			buf = _mix(buf, _tone(dur * 0.95, _hz(nt[0]), _hz(nt[0]), "square", 0.16), pos)
		pos += int(dur * RATE)

	for b in BASS.size():
		for q in 4:
			var note: int = BASS[b] + (12 if q % 2 == 1 else 0)
			var start := b * bar_len + int(q * bar_len / 4.0)
			buf = _mix(buf, _tone(eighth * 1.8, _hz(note), _hz(note), "tri", 0.35), start)
			buf = _mix(buf, _tone(0.03, 0, 0, "noise", 0.08), start + int(bar_len / 8.0))

	buf.resize(total)
	return _wav(buf, true)


func _hz(midi: float) -> float:
	return 440.0 * pow(2.0, (midi - 69.0) / 12.0)
