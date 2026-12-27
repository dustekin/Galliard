extends Node

const ACTION_LABELS := {
	"move_up": "Move up",
	"move_down": "Move down",
	"move_left": "Move left",
	"move_right": "Move right",
	"run": "Run",
	"attack": "Attack",
	"power": "Power",
}

const DEFAULT_KEYS := {
	"move_up": [KEY_W, KEY_KP_8, KEY_KP_7, KEY_KP_9],
	"move_down": [KEY_S, KEY_KP_2, KEY_KP_1, KEY_KP_3],
	"move_left": [KEY_A, KEY_KP_4, KEY_KP_7, KEY_KP_1],
	"move_right": [KEY_D, KEY_KP_6, KEY_KP_9, KEY_KP_3],
	"run": [KEY_SHIFT],
}

var config_path := "user://settings.cfg"
var selected_mod := ""
var fullscreen := false
var last_error := ""


func _ready() -> void:
	reset_bindings()
	for bus_name in ["Music", "SFX"]:
		if AudioServer.get_bus_index(bus_name) == -1:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, bus_name)
	load_settings()


func load_settings() -> void:
	last_error = ""
	if not FileAccess.file_exists(config_path):
		return
	var config := ConfigFile.new()
	var error := config.load(config_path)
	if error != OK:
		_report_error("Cannot read settings: %s" % error_string(error))
		return
	var saved_fullscreen: Variant = config.get_value("display", "fullscreen", false)
	if saved_fullscreen is bool:
		fullscreen = saved_fullscreen
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)
	else:
		_report_error("Invalid fullscreen setting.")
	var saved_mod: Variant = config.get_value("mods", "selected", "")
	if saved_mod is String:
		selected_mod = saved_mod
	else:
		_report_error("Invalid saved mod selection.")
	for bus_name in ["Music", "SFX"]:
		var volume: Variant = config.get_value("audio", bus_name + "_volume", 1.0)
		var muted: Variant = config.get_value("audio", bus_name + "_muted", false)
		var index := AudioServer.get_bus_index(bus_name)
		if (volume is float or volume is int) and is_finite(float(volume)) and volume >= 0.0 and volume <= 1.0:
			AudioServer.set_bus_volume_linear(index, float(volume))
		else:
			_report_error("Invalid %s volume." % bus_name)
		if muted is bool:
			AudioServer.set_bus_mute(index, muted)
		else:
			_report_error("Invalid %s mute setting." % bus_name)
	var bindings := {}
	var alternatives := {}
	for action in ACTION_LABELS:
		var current := InputMap.action_get_events(action)
		alternatives[action] = current.slice(1)
		bindings[action] = current[0]
		if not config.has_section_key("bindings", action):
			continue
		var saved: Variant = config.get_value("bindings", action)
		if not saved is Dictionary or not saved.has("type") or not saved.has("code") or not saved.code is int:
			_report_error("Invalid binding for %s." % action)
			return
		var event: InputEvent
		if saved.type == "key":
			if saved.code <= 0 or saved.code in [KEY_ESCAPE, KEY_R]:
				_report_error("Invalid key for %s." % action)
				return
			event = _key_event(saved.code)
		elif saved.type == "mouse":
			if saved.code not in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE, MOUSE_BUTTON_XBUTTON1, MOUSE_BUTTON_XBUTTON2]:
				_report_error("Invalid mouse button for %s." % action)
				return
			event = _mouse_event(saved.code)
		else:
			_report_error("Invalid binding type for %s." % action)
			return
		bindings[action] = event
	for action in ACTION_LABELS:
		var event: InputEvent = bindings[action]
		for other in ACTION_LABELS:
			if other == action:
				continue
			if bindings[other].as_text() == event.as_text():
				_report_error("Conflicting binding for %s." % action)
				return
			for alternative in alternatives[other]:
				if alternative.as_text() == event.as_text():
					_report_error("Conflicting binding for %s." % action)
					return
	for action in ACTION_LABELS:
		InputMap.action_erase_events(action)
		InputMap.action_add_event(action, bindings[action])
		for alternative in alternatives[action]:
			if alternative.as_text() != bindings[action].as_text():
				InputMap.action_add_event(action, alternative)


func save_settings() -> String:
	var config := ConfigFile.new()
	config.set_value("display", "fullscreen", fullscreen)
	config.set_value("mods", "selected", selected_mod)
	for bus_name in ["Music", "SFX"]:
		var index := AudioServer.get_bus_index(bus_name)
		config.set_value("audio", bus_name + "_volume", AudioServer.get_bus_volume_linear(index))
		config.set_value("audio", bus_name + "_muted", AudioServer.is_bus_mute(index))
	for action in ACTION_LABELS:
		var events := InputMap.action_get_events(action)
		if events.is_empty():
			_report_error("No binding for %s." % action)
			return last_error
		var event := events[0]
		if event is InputEventKey:
			config.set_value("bindings", action, {"type": "key", "code": event.physical_keycode})
		elif event is InputEventMouseButton:
			config.set_value("bindings", action, {"type": "mouse", "code": event.button_index})
	var error := config.save(config_path)
	if error != OK:
		_report_error("Cannot save settings: %s" % error_string(error))
		return last_error
	last_error = ""
	return ""


func _report_error(message: String) -> void:
	last_error = message
	push_warning(message)


func reset_bindings() -> void:
	for action in ACTION_LABELS:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		InputMap.action_erase_events(action)
		if DEFAULT_KEYS.has(action):
			for key in DEFAULT_KEYS[action]:
				InputMap.action_add_event(action, _key_event(key))
		else:
			InputMap.action_add_event(action, _mouse_event(MOUSE_BUTTON_LEFT if action == "attack" else MOUSE_BUTTON_RIGHT))


func rebind(action: String, event: InputEvent) -> String:
	if not ACTION_LABELS.has(action):
		return "Unknown action."
	var binding: InputEvent
	if event is InputEventKey:
		if event.keycode in [KEY_ESCAPE, KEY_R] or event.physical_keycode in [KEY_ESCAPE, KEY_R]:
			return "Escape and R are reserved."
		var code: int = event.physical_keycode if event.physical_keycode != 0 else event.keycode
		if code == 0:
			return "This key cannot be assigned."
		binding = _key_event(code)
	elif event is InputEventMouseButton:
		if event.button_index not in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE, MOUSE_BUTTON_XBUTTON1, MOUSE_BUTTON_XBUTTON2]:
			return "Use a mouse button, not the scroll wheel."
		binding = _mouse_event(event.button_index)
	else:
		return "Use a key or mouse button."
	for other in ACTION_LABELS:
		if other != action:
			for existing in InputMap.action_get_events(other):
				if existing.as_text() == binding.as_text():
					return "Already assigned to %s." % ACTION_LABELS[other]
	var existing_events := InputMap.action_get_events(action)
	InputMap.action_erase_events(action)
	InputMap.action_add_event(action, binding)
	for old in existing_events.slice(1):
		if old.as_text() != binding.as_text():
			InputMap.action_add_event(action, old)
	return ""


func binding_text(action: String) -> String:
	var events := InputMap.action_get_events(action)
	return events[0].as_text() if not events.is_empty() else "Unassigned"


func _key_event(code: int) -> InputEventKey:
	var event := InputEventKey.new()
	event.physical_keycode = code
	return event


func _mouse_event(button: int) -> InputEventMouseButton:
	var event := InputEventMouseButton.new()
	event.button_index = button
	return event
