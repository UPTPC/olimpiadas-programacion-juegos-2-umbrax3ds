class_name AudioPCM
extends RefCounted
## Utilidades compartidas para codificar buffers de audio flotantes a PCM de 16 bits.


static func encode_pcm16_range(samples: PackedFloat32Array, pcm: PackedByteArray,
		start_index: int, end_index: int) -> void:
	for index in range(start_index, end_index):
		pcm.encode_s16(index * 2, roundi(clampf(samples[index], -1.0, 1.0) * 32767.0))


static func build_wav(pcm: PackedByteArray, mix_rate: int, sample_count: int,
		loop_forward: bool = false) -> AudioStreamWAV:
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = mix_rate
	stream.data = pcm
	if loop_forward:
		stream.loop_end = sample_count
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	return stream


static func encode_wav(samples: PackedFloat32Array, mix_rate: int,
		loop_forward: bool = false) -> AudioStreamWAV:
	var pcm := PackedByteArray()
	pcm.resize(samples.size() * 2)
	encode_pcm16_range(samples, pcm, 0, samples.size())
	return build_wav(pcm, mix_rate, samples.size(), loop_forward)
