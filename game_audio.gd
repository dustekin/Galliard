extends Node

const SAMPLE_RATE := 22050

var music: AudioStreamPlayer
var effects: AudioStreamPlayer
var shot_effect: AudioStreamPlayer
var power_sounds := {}
var default_music: AudioStreamWAV
var default_shot: AudioStreamWAV


func _ready() -> void:
	music = AudioStreamPlayer.new()
	music.bus = "Music"
	default_music = _make_music()
	music.stream = GameMods.music if GameMods.music != null else default_music
	add_child(music)
	effects = AudioStreamPlayer.new()
	effects.bus = "SFX"
	add_child(effects)
	shot_effect = AudioStreamPlayer.new()
	shot_effect.bus = "SFX"
	add_child(shot_effect)
	default_shot = _make_effect("shot")
	for power in ["flame", "sonic", "sniper", "wraith"]:
		power_sounds[power] = _make_effect(power)
	GameMods.changed.connect(_on_mod_changed)
	music.play()


func _on_mod_changed() -> void:
	music.stop()
	music.stream = GameMods.music if GameMods.music != null else default_music
	music.play()


func _exit_tree() -> void:
	music.stop()
	effects.stop()
	shot_effect.stop()


func play_power(power: String) -> void:
	if not power_sounds.has(power):
		push_error("No sound configured for power: %s" % power)
		return
	effects.stream = GameMods.sounds.get(power, power_sounds[power])
	effects.play()


func play_shot() -> void:
	shot_effect.stream = GameMods.sounds.get("shot", default_shot)
	shot_effect.play()


func _make_music() -> AudioStreamWAV:
	var notes := [220.0, 261.63, 329.63, 293.66, 261.63, 220.0, 196.0, 220.0,
		174.61, 220.0, 261.63, 293.66, 261.63, 220.0, 196.0, 164.81,
		196.0, 246.94, 293.66, 329.63, 293.66, 246.94, 220.0, 196.0,
		174.61, 220.0, 261.63, 220.0, 196.0, 164.81, 196.0, 220.0]
	var bass := [110.0, 87.31, 98.0, 82.41]
	var frames := SAMPLE_RATE * 16
	var data := PackedByteArray()
	data.resize(frames * 2)
	for frame in frames:
		var time := float(frame) / SAMPLE_RATE
		var note: float = notes[int(time * 2.0)]
		var envelope := minf(1.0, fposmod(time, 0.5) * 30.0) * minf(1.0, (0.5 - fposmod(time, 0.5)) * 20.0)
		var wave := 1.0 if sin(TAU * note * time) >= 0.0 else -1.0
		var bass_wave := 1.0 if sin(TAU * bass[int(time / 4.0)] * time) >= 0.0 else -1.0
		data.encode_s16(frame * 2, int(wave * envelope * 1800.0 + bass_wave * 900.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = SAMPLE_RATE
	stream.data = data
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_end = frames
	return stream


func _make_effect(power: String) -> AudioStreamWAV:
	var frequencies := {"flame": 180.0, "sonic": 440.0, "sniper": 800.0, "wraith": 300.0, "shot": 620.0}
	var frames := int(SAMPLE_RATE * 0.25)
	var data := PackedByteArray()
	data.resize(frames * 2)
	for frame in frames:
		var time := float(frame) / SAMPLE_RATE
		var frequency: float = frequencies[power]
		if power == "sonic":
			frequency += time * 1200.0
		elif power == "wraith":
			frequency -= time * 500.0
		var envelope := 1.0 - float(frame) / frames
		data.encode_s16(frame * 2, int(sin(TAU * frequency * time) * envelope * 7000.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = SAMPLE_RATE
	stream.data = data
	return stream
