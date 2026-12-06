class_name BogAudio
extends Node 

const MIX_RATE := 22050

var muted := false
var _players: Dictionary = {}

func _ready() -> void:
	_register("place", _tone_wav(320.0, 440.0, 0.055, 0.22, false), 4)
	_register("gate", _tone_wav(210.0, 150.0, 0.065, 0.26, true), 3)
	_register("pump", _tone_wav(280.0, 110.0, 0.14, 0.24, false), 2)
	_register("collect", _tone_wav(660.0, 880.0, 0.08, 0.20, true), 4)
	_register("lost", _tone_wav(190.0, 125.0, 0.09, 0.20, true), 2)
	_register("error", _tone_wav(155.0, 130.0, 0.075, 0.20, true), 2)
	_register("upgrade", _chord_wav([440.0, 554.37, 659.25], 0.075, 0.22), 2)
	_register("win", _chord_wav([523.25, 659.25, 783.99, 1046.5], 0.09, 0.24), 1)
	_register("lose", _chord_wav([392.0, 349.23, 311.13, 261.63], 0.11, 0.22), 1)

func play(sfx_name: String, pitch_jitter: float = 0.0) -> void:
	if muted or not _players.has(sfx_name):
		return
	
	var player: AudioStreamPlayer = _players[sfx_name]
	player.pitch_scale = (
		1.0 + randf_range(-pitch_jitter, pitch_jitter)
		if pitch_jitter > 0.0
		else 1.0
	)
	player.play()

func _register(sfx_name: String, stream: AudioStreamWAV, polyphony: int) -> void:
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.max_polyphony = polyphony
	add_child(player)
	_players[sfx_name] = player

func _tone_wav(
	start_f: float,
	end_f: float,
	duration: float,
	volume: float,
	triangle: bool
) -> AudioStreamWAV:
	var sample_count := maxi(1, int(duration * MIX_RATE))
	var bytes := PackedByteArray()
	bytes.resize(sample_count * 2)
	
	var phase := 0.0
	for i in range(sample_count):
		var t := float(i) / float(sample_count)
		var freq := lerpf(start_f, end_f, t)
		phase = fmod(phase + freq / float(MIX_RATE), 1.0)
		
		var wave := (1.0 - 4.0 * absf(phase - 0.5)) if triangle else sin(phase * TAU)
		var attack := minf(1.0, float(i) / 120.0)
		var decay := pow(1.0 - t, 1.5)
		var sample := clampi(int(wave * volume * attack * decay * 32767.0), -32768, 32767)
		bytes.encode_s16(i * 2, sample)
	
	return _build_wav(bytes)

func _chord_wav(notes: Array, note_duration: float, volume: float) -> AudioStreamWAV:
	var note_samples := maxi(1, int(note_duration * MIX_RATE))
	var bytes := PackedByteArray()
	bytes.resize(note_samples * notes.size() * 2)
	
	var phase := 0.0
	for n_idx in range(notes.size()):
		var freq := float(notes[n_idx])
		for i in range(note_samples):
			var t := float(i) / float(note_samples)
			phase = fmod(phase + freq / float(MIX_RATE), 1.0)
			var attack := minf(1.0, float(i) / 100.0)
			var decay := 1.0 - t * 0.75
			var sample := clampi(int(sin(phase * TAU) * volume * attack * decay * 32767.0), -32768, 32767)
			bytes.encode_s16((n_idx * note_samples + i) * 2, sample)
	
	return _build_wav(bytes)

func _build_wav(bytes: PackedByteArray) -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = MIX_RATE
	wav.stereo = false
	wav.data = bytes
	return wav
