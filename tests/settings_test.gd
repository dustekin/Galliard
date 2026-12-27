extends Node

var failures := 0


func _ready() -> void:
	GameSettings.config_path = OS.get_environment("GALLIARD_TEST_SETTINGS")
	var mode := OS.get_environment("GALLIARD_TEST_MODE")
	if GameSettings.config_path.is_empty() or mode not in ["write", "read"]:
		printerr("Test requires GALLIARD_TEST_SETTINGS and GALLIARD_TEST_MODE.")
		get_tree().quit(1)
		return
	var music_bus := AudioServer.get_bus_index("Music")
	var sfx_bus := AudioServer.get_bus_index("SFX")
	if mode == "write":
		GameSettings.fullscreen = true
		GameSettings.selected_mod = "Example"
		AudioServer.set_bus_volume_linear(music_bus, 0.3)
		AudioServer.set_bus_mute(sfx_bus, true)
		var event := InputEventKey.new()
		event.physical_keycode = KEY_E
		check(GameSettings.rebind("move_down", event).is_empty(), "Free the down key.")
		event.physical_keycode = KEY_S
		check(GameSettings.rebind("move_up", event).is_empty(), "Reuse the freed key.")
		check(GameSettings.save_settings().is_empty(), "Save settings.")
	else:
		GameSettings.reset_bindings()
		GameSettings.fullscreen = false
		GameSettings.selected_mod = ""
		AudioServer.set_bus_volume_linear(music_bus, 1.0)
		AudioServer.set_bus_mute(sfx_bus, false)
		GameSettings.load_settings()
		check(GameSettings.last_error.is_empty(), "Load settings without errors.")
		check(GameSettings.fullscreen, "Fullscreen persists.")
		check(GameSettings.selected_mod == "Example", "Mod selection persists.")
		check(is_equal_approx(AudioServer.get_bus_volume_linear(music_bus), 0.3), "Music volume persists.")
		check(AudioServer.is_bus_mute(sfx_bus), "Effects mute persists.")
		var event := InputEventKey.new()
		event.physical_keycode = KEY_S
		check(InputMap.action_has_event("move_up", event), "Rebound key persists.")
		event.physical_keycode = KEY_E
		check(InputMap.action_has_event("move_down", event), "The other rebound key persists.")
		event.physical_keycode = KEY_KP_8
		check(InputMap.action_has_event("move_up", event), "Keypad alternative persists.")
	GameAudio.music.stop()
	await get_tree().create_timer(0.5).timeout
	if failures == 0:
		print("Settings %s passed." % mode)
	get_tree().quit(1 if failures else 0)


func check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		printerr("FAIL: " + message)
