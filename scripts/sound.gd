extends Node
## Sonidos breves partido a partido. Se comparten las muestras, no su reproducción.

const SAMPLE_RATE := 12000
const EFFECT_LEVEL := -7.0

static var _sample_cache: Dictionary[String, AudioStreamWAV] = {}
var _effects: Dictionary[String, AudioStreamPlayer] = {}
var _muted := false
var _playback_enabled := false


class Tone:
	# Un tono puede deslizar su frecuencia, como el silbido del impulso.
	var start: float
	var length: float
	var from_hz: float
	var to_hz: float
	var gain: float

	func _init(at: float, duration: float, pitch: float, end_pitch: float, volume: float) -> void:
		start = at
		length = duration
		from_hz = pitch
		to_hz = end_pitch
		gain = volume


func _ready() -> void:
	_playback_enabled = DisplayServer.get_name() != "headless"
	_add_cue("jump", 0.22, 0.09, [
		Tone.new(0.0, 0.18, 248.0, 530.0, 0.47),
		Tone.new(0.035, 0.16, 370.0, 690.0, 0.08),
	])
	_add_cue("firefly", 0.29, 0.14, [
		Tone.new(0.0, 0.17, 660.0, 656.0, 0.34),
		Tone.new(0.047, 0.23, 988.0, 986.0, 0.25),
		Tone.new(0.075, 0.15, 1320.0, 1317.0, 0.07),
	])
	_add_cue("stomp", 0.19, 0.24, [
		Tone.new(0.0, 0.18, 145.0, 46.0, 0.59),
		Tone.new(0.0, 0.075, 357.0, 94.0, 0.22),
	])
	_add_cue("dash", 0.22, 0.22, [
		Tone.new(0.0, 0.22, 172.0, 730.0, 0.36),
		Tone.new(0.02, 0.16, 244.0, 938.0, 0.14),
	])
	_add_cue("charge", 0.40, 0.13, [
		Tone.new(0.0, 0.24, 587.33, 587.33, 0.30),
		Tone.new(0.08, 0.30, 1174.66, 1174.66, 0.19),
	])
	_add_cue("hit", 0.26, 0.32, [
		Tone.new(0.0, 0.25, 245.0, 98.0, 0.42),
		Tone.new(0.008, 0.14, 156.0, 61.0, 0.18),
	])
	_add_cue("checkpoint", 0.92, 0.11, [
		Tone.new(0.0, 0.64, 293.66, 293.66, 0.32),
		Tone.new(0.075, 0.68, 440.0, 440.0, 0.27),
		Tone.new(0.15, 0.61, 523.25, 523.25, 0.19),
		Tone.new(0.22, 0.69, 659.25, 659.25, 0.18),
	])
	_add_cue("death", 0.55, 0.19, [
		Tone.new(0.0, 0.42, 214.0, 77.0, 0.47),
		Tone.new(0.035, 0.30, 315.0, 142.0, 0.21),
		Tone.new(0.13, 0.40, 140.0, 53.0, 0.26),
	])
	_add_cue("victory", 1.52, 0.14, [
		Tone.new(0.0, 0.50, 293.66, 293.66, 0.32),
		Tone.new(0.15, 0.42, 440.0, 440.0, 0.24),
		Tone.new(0.30, 0.43, 523.25, 523.25, 0.21),
		Tone.new(0.45, 0.60, 659.25, 659.25, 0.22),
		Tone.new(0.65, 0.86, 587.33, 587.33, 0.31),
		Tone.new(0.65, 0.82, 440.0, 440.0, 0.16),
		Tone.new(0.65, 0.79, 369.99, 369.99, 0.14),
	])

func _exit_tree() -> void:
	for player in _effects.values():
		if is_instance_valid(player):
			player.stop()
			player.stream = null


func cue(kind: String, count: int = 0) -> void:
	if not _playback_enabled or _muted or not _effects.has(kind):
		return
	var sound: AudioStreamPlayer = _effects[kind]
	if kind == "firefly":
		sound.pitch_scale = 1.0 + float(posmod(count, 6)) * 0.025
	sound.play()


func set_muted(muted: bool) -> void:
	_muted = muted
	if muted:
		for sound in _effects.values():
			sound.stop()


func _add_cue(kind: String, duration: float, harmonics: float, tones: Array[Tone]) -> void:
	if not _sample_cache.has(kind):
		var samples := PackedFloat32Array()
		samples.resize(ceili(duration * SAMPLE_RATE))
		for tone in tones:
			_mix_tone(samples, tone, harmonics)
		_sample_cache[kind] = _create_stream(samples)

	var sound := AudioStreamPlayer.new()
	sound.name = kind.capitalize()
	sound.stream = _sample_cache[kind]
	sound.volume_db = EFFECT_LEVEL
	sound.max_polyphony = 3
	add_child(sound)
	_effects[kind] = sound


func _mix_tone(samples: PackedFloat32Array, tone: Tone, harmonics: float,
		attack: float = 0.009) -> void:
	var first := roundi(tone.start * SAMPLE_RATE)
	var duration := minf(tone.length, float(samples.size() - first) / SAMPLE_RATE)
	var count := floori(duration * SAMPLE_RATE)
	var change := (tone.to_hz - tone.from_hz) / tone.length
	var sample_time := 1.0 / float(SAMPLE_RATE)
	for index in range(count):
		var seconds := float(index) * sample_time
		var progress := float(index) / float(count)
		var rise := smoothstep(0.0, attack, seconds)
		var fall := (1.0 - progress) * (1.0 - progress)
		var phase := TAU * (tone.from_hz * seconds + 0.5 * change * seconds * seconds)
		var wave := sin(phase) + sin(phase * 2.0) * harmonics + sin(phase * 3.0) * harmonics * 0.27
		samples[first + index] += wave * tone.gain * rise * fall


func _create_stream(samples: PackedFloat32Array) -> AudioStreamWAV:
	# Convierte las muestras flotantes de la mezcla en audio PCM de 16 bits.
	var pcm := PackedByteArray()
	pcm.resize(samples.size() * 2)
	for index in range(samples.size()):
		pcm.encode_s16(index * 2, roundi(clampf(samples[index], -1.0, 1.0) * 32767.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = SAMPLE_RATE
	stream.data = pcm
	return stream
