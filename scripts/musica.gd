extends Node
## La partitura vive en el código. Prepara el audio en segundo plano o por porciones sin bloquear el hilo principal.

const AudioPCM := preload("res://scripts/audio_pcm.gd")

const RATE := 16000
const TIME_BUDGET_USEC := 3000
const FRAME_CHUNK := 2048
const ENCODE_CHUNK := 8192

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


class _NoteEvent:
	var offset: int
	var frames: int
	var rate: float
	var gain: float
	var voice: int

	func _init(sample_offset: int, frame_count: int, phase_rate: float,
			note_gain: float, note_voice: int) -> void:
		offset = sample_offset
		frames = frame_count
		rate = phase_rate
		gain = note_gain
		voice = note_voice


class _RenderJob:
	var theme: String
	var samples: PackedFloat32Array
	var bytes: PackedByteArray
	var notes: Array[_NoteEvent]
	var note_index := 0
	var frame_index := 0
	var encode_index := 0

	func _init(track_theme: String, sample_count: int, track_notes: Array[_NoteEvent]) -> void:
		theme = track_theme
		samples = PackedFloat32Array()
		samples.resize(sample_count)
		bytes = PackedByteArray()
		bytes.resize(sample_count * 2)
		notes = track_notes


var _player: AudioStreamPlayer
var _tracks: Dictionary[String, AudioStreamWAV] = {}
var _jobs: Dictionary[String, int] = {}
var _sliced_queue: Array[_RenderJob] = []
var _theme := ""
var _wanted_theme := ""
var _muted := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_player = AudioStreamPlayer.new()
	_player.volume_db = -9.5
	add_child(_player)


func _process(_delta: float) -> void:
	if _sliced_queue.is_empty():
		return
	var start_usec := Time.get_ticks_usec()
	while not _sliced_queue.is_empty():
		var job := _sliced_queue[0]
		if _advance_sliced_job(job, start_usec):
			_sliced_queue.pop_front()
			var stream := AudioPCM.build_wav(job.bytes, RATE, job.samples.size(), true)
			_on_track_ready(job.theme, stream)
		if Time.get_ticks_usec() - start_usec >= TIME_BUDGET_USEC:
			break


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
	for queued in _sliced_queue:
		if queued.theme == theme:
			return
	if OS.has_feature("threads"):
		_jobs[theme] = WorkerThreadPool.add_task(_render_in_background.bind(theme), false,
			"Música de Pharus: %s" % theme)
	else:
		# En Web sin hilos, se sintetiza por porciones para evitar congelar el móvil.
		var job := _create_render_job(theme)
		if theme == _wanted_theme:
			_sliced_queue.push_front(job)
		else:
			_sliced_queue.append(job)


func _render_in_background(theme: String) -> void:
	# El trabajador solo usa datos locales. La reproducción pertenece al hilo principal.
	var stream := render(theme)
	_receive_track.call_deferred(theme, stream)


func _receive_track(theme: String, stream: AudioStreamWAV) -> void:
	WorkerThreadPool.wait_for_task_completion(_jobs[theme])
	_jobs.erase(theme)
	_on_track_ready(theme, stream)


func _on_track_ready(theme: String, stream: AudioStreamWAV) -> void:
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
	_sliced_queue.clear()
	_player.stop()
	_player.stream = null
	_tracks.clear()


func render(theme: String) -> AudioStreamWAV:
	var job := _create_render_job(theme)
	for note in job.notes:
		_note_range(job.samples, note, 0, note.frames)
	return AudioPCM.encode_wav(job.samples, RATE, true)


func _create_render_job(theme: String) -> _RenderJob:
	# Tres arreglos de la misma melodía: presentación, recorrido y combate.
	var boss := theme == "guardian"
	var field := theme == "ruta"
	var tempo := 132.0 if boss else (110.0 if field else 88.0)
	var beat := 60.0 / tempo
	var sample_count := roundi(beat * 4.0 * CHORDS.size() * RATE)
	var notes: Array[_NoteEvent] = []
	for bar in CHORDS.size():
		var start := bar * 4.0 * beat
		var chord: Array = CHORDS[bar]
		for voice in range(1, 4):
			_append_note(notes, sample_count, start, beat * 3.97, chord[voice], 0.045, 0)
		for hit: float in [0.0, 2.0, 3.5] if boss else [0.0, 2.0]:
			_append_note(notes, sample_count, start + hit * beat, beat * 0.89, chord[0], 0.18, 2)
		for step in range(8):
			var position := start + step * 0.5 * beat
			var pitch: int = MELODY[bar][step]
			if pitch >= 0:
				_append_note(notes, sample_count, position, beat * (0.56 if boss else 0.88), pitch,
					0.19 if not boss else 0.147, 1)
			if field or boss:
				var echo: int = chord[1 + (step % 3)] + 12
				_append_note(notes, sample_count, position + beat * 0.25, beat * 0.24, echo,
					0.078 if not boss else 0.11, 1)
			if boss and step % 2 == 0:
				_append_note(notes, sample_count, position, beat * 0.34, 28, 0.092, 2)
	return _RenderJob.new(theme, sample_count, notes)


func _append_note(notes: Array[_NoteEvent], sample_count: int, start: float, length: float,
		midi: int, gain: float, voice: int) -> void:
	var offset := roundi(start * RATE)
	var frames := mini(roundi(length * RATE), sample_count - offset)
	if frames <= 0:
		return
	var rate := TAU * 440.0 * pow(2.0, float(midi - 69) / 12.0) / RATE
	notes.append(_NoteEvent.new(offset, frames, rate, gain, voice))


func _advance_sliced_job(job: _RenderJob, start_usec: int) -> bool:
	while job.note_index < job.notes.size():
		var note := job.notes[job.note_index]
		var next_frame := mini(job.frame_index + FRAME_CHUNK, note.frames)
		_note_range(job.samples, note, job.frame_index, next_frame)
		job.frame_index = next_frame
		if job.frame_index >= note.frames:
			job.note_index += 1
			job.frame_index = 0
		if Time.get_ticks_usec() - start_usec >= TIME_BUDGET_USEC:
			return false

	var total := job.samples.size()
	while job.encode_index < total:
		var next_encode := mini(job.encode_index + ENCODE_CHUNK, total)
		AudioPCM.encode_pcm16_range(job.samples, job.bytes, job.encode_index, next_encode)
		job.encode_index = next_encode
		if Time.get_ticks_usec() - start_usec >= TIME_BUDGET_USEC:
			return false

	return true


func _note_range(samples: PackedFloat32Array, note: _NoteEvent, from_frame: int, to_frame: int) -> void:
	var inv_frames := 1.0 / float(note.frames)
	var attack_end := 0.16 if note.voice == 0 else 0.027
	for frame in range(from_frame, to_frame):
		var progress := float(frame) * inv_frames
		var attack := smoothstep(0.0, attack_end, progress)
		var release := 1.0 - smoothstep(0.42, 0.998, progress)
		var phase := float(frame) * note.rate
		# Las voces comparten la nota. La envolvente y sus armónicos cambian el timbre.
		var signal_value := sin(phase)
		if note.voice == 0:
			signal_value = (sin(phase * 1.003) + sin(phase * 0.997)) * 0.5 + 0.15 * sin(phase * 2.0)
		elif note.voice == 1:
			signal_value += 0.28 * sin(phase * 2.0) + (1.0 - progress) * 0.17 * sin(phase * 4.016)
		else:
			signal_value += 0.24 * sin(phase * 2.0) + 0.12 * sin(phase * 3.0)
		samples[note.offset + frame] += signal_value * note.gain * attack * release
