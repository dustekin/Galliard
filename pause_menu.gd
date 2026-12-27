extends CanvasLayer

var panel: PanelContainer
var status: Label
var binding_buttons := {}
var capturing := ""
var mod_picker: OptionButton


func _ready() -> void:
	panel = PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.offset_left = -300
	panel.offset_right = 300
	panel.offset_top = -300
	panel.offset_bottom = 300
	add_child(panel)

	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 12)
	panel.add_child(margin)
	var scroll := ScrollContainer.new()
	margin.add_child(scroll)
	var content := VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(content)

	var title := Label.new()
	title.text = "Paused - Settings"
	content.add_child(title)
	var fullscreen := CheckButton.new()
	fullscreen.text = "Fullscreen"
	fullscreen.button_pressed = GameSettings.fullscreen
	fullscreen.toggled.connect(_set_fullscreen)
	content.add_child(fullscreen)
	for bus_name in ["Music", "SFX"]:
		_add_audio_controls(content, bus_name)

	var mod_row := HBoxContainer.new()
	var mod_label := Label.new()
	mod_label.text = "Mod pack"
	mod_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mod_row.add_child(mod_label)
	mod_picker = OptionButton.new()
	mod_picker.add_item("Default")
	for pack in GameMods.packs:
		mod_picker.add_item(pack)
		if pack == GameMods.selected:
			mod_picker.select(mod_picker.item_count - 1)
	mod_picker.item_selected.connect(_select_mod)
	mod_row.add_child(mod_picker)
	var default_mod := Button.new()
	default_mod.text = "Use default"
	default_mod.pressed.connect(func():
		mod_picker.select(0)
		_select_mod(0)
	)
	mod_row.add_child(default_mod)
	content.add_child(mod_row)

	var controls := Label.new()
	controls.text = "Controls (click to change; Escape cancels)"
	content.add_child(controls)
	for action in GameSettings.ACTION_LABELS:
		var row := HBoxContainer.new()
		var label := Label.new()
		label.text = GameSettings.ACTION_LABELS[action]
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(label)
		var button := Button.new()
		button.custom_minimum_size.x = 180
		button.pressed.connect(_start_capture.bind(action))
		row.add_child(button)
		binding_buttons[action] = button
		content.add_child(row)
	var reset := Button.new()
	reset.text = "Reset controls to defaults"
	reset.pressed.connect(_reset_controls)
	content.add_child(reset)
	status = Label.new()
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(status)
	var resume := Button.new()
	resume.text = "Resume"
	resume.pressed.connect(func(): get_parent().set_paused(false))
	content.add_child(resume)
	_refresh_bindings()
	panel.hide()


func set_menu_visible(value: bool) -> void:
	capturing = ""
	status.text = GameMods.scan_error if not GameMods.scan_error.is_empty() else GameSettings.last_error
	_refresh_bindings()
	panel.visible = value


func _input(event: InputEvent) -> void:
	if capturing.is_empty():
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			status.text = "Binding cancelled."
		else:
			status.text = GameSettings.rebind(capturing, event)
			if status.text.is_empty():
				status.text = GameSettings.save_settings()
		capturing = ""
		_refresh_bindings()
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.pressed:
		status.text = GameSettings.rebind(capturing, event)
		if status.text.is_empty():
			status.text = GameSettings.save_settings()
		capturing = ""
		_refresh_bindings()
		get_viewport().set_input_as_handled()


func _start_capture(action: String) -> void:
	capturing = action
	status.text = "Press a key or mouse button for %s." % GameSettings.ACTION_LABELS[action]
	binding_buttons[action].text = "Waiting..."


func _refresh_bindings() -> void:
	for action in binding_buttons:
		binding_buttons[action].text = GameSettings.binding_text(action)


func _reset_controls() -> void:
	GameSettings.reset_bindings()
	var error := GameSettings.save_settings()
	status.text = "Controls reset." if error.is_empty() else error
	_refresh_bindings()


func _select_mod(index: int) -> void:
	var name := "" if index == 0 else mod_picker.get_item_text(index)
	var error := GameMods.select_pack(name)
	if not error.is_empty():
		status.text = error
		var previous := 0
		for item in range(1, mod_picker.item_count):
			if mod_picker.get_item_text(item) == GameMods.selected:
				previous = item
				break
		mod_picker.select(previous)
	else:
		GameMods.scan_error = ""
		GameSettings.selected_mod = name
		var save_error := GameSettings.save_settings()
		status.text = ("Mod pack applied." if not name.is_empty() else "Default assets restored.") if save_error.is_empty() else save_error


func _set_fullscreen(enabled: bool) -> void:
	GameSettings.fullscreen = enabled
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if enabled else DisplayServer.WINDOW_MODE_WINDOWED)
	_save_from_control()


func _save_from_control() -> void:
	var error := GameSettings.save_settings()
	if not error.is_empty():
		status.text = error


func _add_audio_controls(parent: Control, bus_name: String) -> void:
	var index := AudioServer.get_bus_index(bus_name)
	var row := HBoxContainer.new()
	var label := Label.new()
	label.text = bus_name
	label.custom_minimum_size.x = 70
	row.add_child(label)
	var slider := HSlider.new()
	slider.min_value = 0.0
	slider.max_value = 1.0
	slider.step = 0.01
	slider.value = AudioServer.get_bus_volume_linear(index)
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.value_changed.connect(func(value):
		AudioServer.set_bus_volume_linear(index, value)
		_save_from_control()
	)
	row.add_child(slider)
	var mute := CheckButton.new()
	mute.text = "Mute"
	mute.button_pressed = AudioServer.is_bus_mute(index)
	mute.toggled.connect(func(value):
		AudioServer.set_bus_mute(index, value)
		_save_from_control()
	)
	row.add_child(mute)
	parent.add_child(row)
