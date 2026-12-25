class_name Sound
extends Node
## Every sound is synthesised at startup, so the project ships no audio files.

const RATE := 22050
var effects := {}
var songs: Array[AudioStreamWAV] = []
var voices: Array[AudioStreamPlayer] = []
var music := AudioStreamPlayer.new()
var next := 0
var muted := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in 12:
		var v := AudioStreamPlayer.new()
		add_child(v)
		voices.append(v)
	music.volume_db = -15.0
	add_child(music)
	effects = {
		"dash": tone(0.14, 260, 780, 0.25, 0.3),
		"kill": tone(0.16, 620, 130, 0.4, 0.35),
		"orb": tone(0.09, 880, 1320, 0.22, 0.0),
		"hurt": tone(0.4, 240, 50, 0.6, 0.5),
		"heart": tone(0.3, 440, 1180, 0.35, 0.0),
		"static": tone(0.55, 90, 60, 0.4, 0.95),
		"boom": tone(0.45, 130, 35, 0.6, 0.65),
		"goal": tone(0.6, 520, 1040, 0.4, 0.0),
		"join": tone(0.2, 330, 660, 0.35, 0.0),
		"boss": tone(0.12, 180, 90, 0.5, 0.2),
	}
	var roots := [45, 43, 48, 41, 46, 40, 38]
	var bpms := [126, 112, 138, 100, 130, 92, 148]
	for i in roots.size():
		songs.append(song(roots[i], bpms[i], i))

func play(id: String, pitch := 1.0) -> void:
	if muted:
		return
	var v := voices[next]
	next = (next + 1) % voices.size()
	v.stream = effects[id]
	v.pitch_scale = pitch
	v.volume_db = -7.0
	v.play()

func play_song(index: int) -> void:
	if muted:
		return
	music.stream = songs[index % songs.size()]
	music.play()

func to_wav(samples: PackedFloat32Array, looped: bool) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in samples.size():
		bytes.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32000.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.data = bytes
	if looped:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_end = samples.size()
	return wav

func tone(length: float, from: float, to: float, volume: float, noise: float) -> AudioStreamWAV:
	var out := PackedFloat32Array()
	out.resize(int(length * RATE))
	var phase := 0.0
	for i in out.size():
		var t := float(i) / out.size()
		phase += lerpf(from, to, t) / RATE
		var wave := 0.6 if fmod(phase, 1.0) < 0.5 else -0.6
		out[i] = lerpf(wave, randf_range(-1, 1), noise) * volume * (1.0 - t) * minf(1.0, i / 60.0)
	return to_wav(out, false)

func song(root: int, bpm: int, variant: int) -> AudioStreamWAV:
	var step_len := int(RATE * 60.0 / bpm / 4.0)
	var out := PackedFloat32Array()
	out.resize(step_len * 32)
	var chords := [0, 0, 5, 3] if variant % 2 == 0 else [0, 3, -2, 5]
	var arp := [0, 7, 12, 15, 12, 7, 3, 7]
	for s in 32:
		var chord: int = chords[s / 8]
		var bass := 440.0 * pow(2.0, (root - 12 + chord - 69) / 12.0)
		var lead := 440.0 * pow(2.0, (root + 12 + chord + arp[(s + variant) % 8] - 69) / 12.0)
		var bass_on := s % 4 != 3
		var lead_on := (s * 5 + variant) % 8 < 5
		for i in step_len:
			var t := float(i) / RATE
			var fade := 1.0 - float(i) / step_len
			var v := 0.0
			if bass_on:
				v += (absf(fmod(bass * t, 1.0) * 4.0 - 2.0) - 1.0) * 0.5 * fade
			if lead_on:
				v += (0.13 if fmod(lead * t, 1.0) < 0.3 else -0.13) * fade * fade
			if s % 4 == 0:
				v += sin(TAU * 55.0 * exp(-t * 18.0) * t) * 0.6 * exp(-t * 14.0)
			elif s % 2 == 0:
				v += randf_range(-0.2, 0.2) * exp(-t * 60.0)
			out[s * step_len + i] = v * minf(1.0, i / 40.0)
	return to_wav(out, true)
