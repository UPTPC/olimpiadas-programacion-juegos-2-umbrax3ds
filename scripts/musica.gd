extends Node
## La partitura vive en el código. Un trabajador prepara el audio sin detener la imagen.

const RATE := 16000
const CHORDS := [
	[38, 50, 57, 65], [34, 53, 57, 62], [41, 53, 60, 69], [36, 55, 58, 64],
	[38, 50, 57, 65], [34, 53, 57, 62], [43, 55, 62, 70], [33, 52, 55, 61],
]
# Cada columna dura media negra. -1 deja espacio entre las frases.
const MELODY := [
	[69, -1, 74, 77, 76, -1, 74, -1], [72, -1, 69, -1, 65, 67, 69, -1],
	[69, -1, 72, 77, 81, -1, 79, -1], [76, -1, 74, 72, 67, -1, -1, -1],
	[69, 72, 74, -1, 77, 81, 79, -1], [77, -1, 74, 72, 69, -1, 65, -1],
	[67, -1, 70, 74, 77, -1, 74, -1], [76, -1, 73, -1, 69, -1, -1, -1],
]

var _player: AudioStreamPlayer
var _tracks: Dictionary[String, AudioStreamWAV] = {}
var _jobs: Dictionary[String, int] = {}
var _theme := ""
var _wanted_theme := ""
var _muted := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_player = AudioStreamPlayer.new()
	_player.volume_db = -9.5
	add_child(_player)


func play_theme(theme: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	_wanted_theme = theme
	if _tracks.has(theme):
		_start_track(theme)
	else:
		_prepare(theme)


func _prepare(theme: String) -> void:
	if _tracks.has(theme) or _jobs.has(theme):
		return
	_jobs[theme] = WorkerThreadPool.add_task(_render_in_background.bind(theme), false,
		"Música de Pharus: %s" % theme)


func _render_in_background(theme: String) -> void:
	# El trabajador solo usa datos locales. La reproducción pertenece al hilo principal.
	var stream := render(theme)
	_receive_track.call_deferred(theme, stream)


func _receive_track(theme: String, stream: AudioStreamWAV) -> void:
	WorkerThreadPool.wait_for_task_completion(_jobs[theme])
	_jobs.erase(theme)
	_tracks[theme] = stream
	if theme == _wanted_theme:
		_start_track(theme)
	# Aprovecha la portada y el recorrido para preparar el siguiente arreglo.
	if theme == "menu":
		_prepare("ruta")
	elif theme == "ruta":
		_prepare("guardian")


func _start_track(theme: String) -> void:
	if theme == _theme:
		return
	_theme = theme
	_player.stop()
	_player.stream = _tracks[theme]
	_player.play()


func set_muted(muted: bool) -> void:
	_muted = muted
	_player.volume_db = -80.0 if _muted else -9.5


func _exit_tree() -> void:
	# Recoge las tareas pendientes antes de liberar este nodo.
	for job in _jobs.values():
		WorkerThreadPool.wait_for_task_completion(job)
	_player.stop()
	_player.stream = null
	_tracks.clear()


func render(theme: String) -> AudioStreamWAV:
	# Tres arreglos de la misma melodía: presentación, recorrido y combate.
	var boss := theme == "guardian"
	var field := theme == "ruta"
	var tempo := 132.0 if boss else (110.0 if field else 88.0)
	var beat := 60.0 / tempo
	var samples := PackedFloat32Array()
	samples.resize(roundi(beat * 4.0 * CHORDS.size() * RATE))
	for bar in CHORDS.size():
		var start := bar * 4.0 * beat
		var chord: Array = CHORDS[bar]
		for voice in range(1, 4):
			_note(samples, start, beat * 3.97, chord[voice], 0.045, 0)
		for hit in [0.0, 2.0, 3.5] if boss else [0.0, 2.0]:
			_note(samples, start + float(hit) * beat, beat * 0.89, chord[0], 0.18, 2)
		for step in range(8):
			var position := start + step * 0.5 * beat
			var pitch: int = MELODY[bar][step]
			if pitch >= 0:
				_note(samples, position, beat * (0.56 if boss else 0.88), pitch,
					0.19 if not boss else 0.147, 1)
			if field or boss:
				var echo: int = chord[1 + (step % 3)] + 12
				_note(samples, position + beat * 0.25, beat * 0.24, echo, 0.078 if not boss else 0.11, 1)
			if boss and step % 2 == 0:
				_note(samples, position, beat * 0.34, 28, 0.092, 2)
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for index in samples.size():
		bytes.encode_s16(index * 2, roundi(clampf(samples[index], -1.0, 1.0) * 32767.0))
	var output := AudioStreamWAV.new()
	output.data = bytes
	output.format = AudioStreamWAV.FORMAT_16_BITS
	output.mix_rate = RATE
	output.loop_end = samples.size()
	output.loop_mode = AudioStreamWAV.LOOP_FORWARD
	return output


func _note(samples: PackedFloat32Array, start: float, length: float, midi: int, gain: float, voice: int) -> void:
	var offset := roundi(start * RATE)
	var frames := mini(roundi(length * RATE), samples.size() - offset)
	var rate := TAU * 440.0 * pow(2.0, float(midi - 69) / 12.0) / RATE
	for frame in frames:
		var progress := float(frame) / frames
		var attack := smoothstep(0.0, 0.16 if voice == 0 else 0.027, progress)
		var release := 1.0 - smoothstep(0.42, 0.998, progress)
		var phase := float(frame) * rate
		# Las voces comparten la nota. La envolvente y sus armónicos cambian el timbre.
		var signal_value := sin(phase)
		if voice == 0:
			signal_value = (sin(phase * 1.003) + sin(phase * 0.997)) * 0.5 + 0.15 * sin(phase * 2.0)
		elif voice == 1:
			signal_value += 0.28 * sin(phase * 2.0) + (1.0 - progress) * 0.17 * sin(phase * 4.016)
		else:
			signal_value += 0.24 * sin(phase * 2.0) + 0.12 * sin(phase * 3.0)
		samples[offset + frame] += signal_value * gain * attack * release
