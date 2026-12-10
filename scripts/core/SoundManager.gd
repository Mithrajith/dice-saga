class_name SoundManager
extends Node
## Synthesizes crisp, lightweight procedural sound effects at runtime.
## Avoids external audio file dependencies and runs cleanly on Desktop, Android, and Web.

const SAMPLE_RATE := 22050

var muted: bool = false
var _players: Dictionary = {}
var _streams: Dictionary = {}


func _ready() -> void:
	_streams["click"] = _make_tone_wav(680.0, 420.0, 0.045, 0.22)
	_streams["dice"] = _make_dice_rattle_wav()
	_streams["step"] = _make_tone_wav(320.0, 260.0, 0.055, 0.28)
	_streams["enter"] = _make_chord_wav([440.0, 554.37], 0.14, 0.28)
	_streams["capture"] = _make_tone_wav(520.0, 180.0, 0.22, 0.35)
	_streams["home"] = _make_arpeggio_wav([523.25, 659.25, 783.99], 0.075, 0.30)
	_streams["victory"] = _make_arpeggio_wav([523.25, 659.25, 783.99, 1046.5], 0.11, 0.34)

	for key in _streams.keys():
		var asp := AudioStreamPlayer.new()
		asp.stream = _streams[key]
		asp.bus = "Master"
		add_child(asp)
		_players[key] = asp


func _exit_tree() -> void:
	for asp in _players.values():
		if is_instance_valid(asp):
			asp.stop()
			asp.stream = null
	_players.clear()
	_streams.clear()


func set_muted(value: bool) -> void:
	muted = value


func play_ui_click() -> void:
	_play("click")


func play_dice_roll() -> void:
	_play("dice")


func play_token_step() -> void:
	_play("step")


func play_token_enter() -> void:
	_play("enter")


func play_capture() -> void:
	_play("capture")


func play_home_reached() -> void:
	_play("home")


func play_victory() -> void:
	_play("victory")


func _play(key: String) -> void:
	if muted:
		return
	if _players.has(key):
		var asp: AudioStreamPlayer = _players[key]
		asp.play()


func _make_tone_wav(freq_start: float, freq_end: float, duration: float, volume: float) -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * duration)
	var data := PackedByteArray()
	data.resize(count * 2)
	var phase := 0.0
	for i in range(count):
		var t := float(i) / float(maxi(1, count - 1))
		var freq := lerpf(freq_start, freq_end, t)
		var env := pow(1.0 - t, 1.8)
		phase += TAU * freq / float(SAMPLE_RATE)
		var sample := sin(phase) * env * volume
		_write_pcm16(data, i, sample)
	return _wrap_wav(data)


func _make_chord_wav(freqs: Array[float], duration: float, volume: float) -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * duration)
	var data := PackedByteArray()
	data.resize(count * 2)
	for i in range(count):
		var t := float(i) / float(maxi(1, count - 1))
		var env := pow(1.0 - t, 1.5) * minf(1.0, t * 14.0)
		var sample := 0.0
		for f in freqs:
			sample += sin(TAU * f * (float(i) / float(SAMPLE_RATE)))
		sample = (sample / float(freqs.size())) * env * volume
		_write_pcm16(data, i, sample)
	return _wrap_wav(data)


func _make_arpeggio_wav(freqs: Array[float], note_dur: float, volume: float) -> AudioStreamWAV:
	var note_samples := int(SAMPLE_RATE * note_dur)
	var total := note_samples * freqs.size()
	var data := PackedByteArray()
	data.resize(total * 2)
	for n in range(freqs.size()):
		var freq := freqs[n]
		for i in range(note_samples):
			var t := float(i) / float(maxi(1, note_samples - 1))
			var env := pow(1.0 - t, 1.3) * minf(1.0, t * 16.0)
			var idx := n * note_samples + i
			var sample := sin(TAU * freq * (float(i) / float(SAMPLE_RATE))) * env * volume
			_write_pcm16(data, idx, sample)
	return _wrap_wav(data)


func _make_dice_rattle_wav() -> AudioStreamWAV:
	var duration := 0.24
	var count := int(SAMPLE_RATE * duration)
	var data := PackedByteArray()
	data.resize(count * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4217
	for i in range(count):
		var t := float(i) / float(maxi(1, count - 1))
		# 4 crisp wooden clicks spaced across the roll
		var burst := maxf(0.0, sin(t * PI * 8.0))
		var tone := sin(TAU * 420.0 * (float(i) / float(SAMPLE_RATE))) * 0.4
		var noise := rng.randf_range(-0.6, 0.6) * 0.35
		var env := pow(1.0 - t, 0.7) * burst
		_write_pcm16(data, i, (tone + noise) * env * 0.30)
	return _wrap_wav(data)


func _write_pcm16(data: PackedByteArray, sample_idx: int, value: float) -> void:
	var clamped := clampi(int(value * 32767.0), -32768, 32767)
	var byte_idx := sample_idx * 2
	data[byte_idx] = clamped & 0xFF
	data[byte_idx + 1] = (clamped >> 8) & 0xFF


func _wrap_wav(data: PackedByteArray) -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = data
	return wav
