extends Node

signal changed

const Characters = preload("res://characters.gd")
const IMAGE_NAMES := ["background", "player", "enemy", "boss", "kyle", "johnny", "shanny", "santiago"]
const SOUND_NAMES := ["shot", "flame", "sonic", "sniper", "wraith"]

var packs: Array[String] = []
var selected := ""
var textures := {}
var music: AudioStreamOggVorbis
var sounds := {}
var character_overrides := {}
var root_path := ""
var scan_error := ""


func _ready() -> void:
	root_path = _default_root()
	discover(root_path)
	if not scan_error.is_empty():
		push_warning(scan_error)
	if not GameSettings.selected_mod.is_empty():
		var error := select_pack(GameSettings.selected_mod)
		if not error.is_empty():
			scan_error = error
			push_warning(error)


func _default_root() -> String:
	if OS.has_feature("editor"):
		return ProjectSettings.globalize_path("res://").path_join("mods")
	var executable_dir := OS.get_executable_path().get_base_dir()
	if executable_dir.ends_with(".app/Contents/MacOS"):
		executable_dir = executable_dir.get_base_dir().get_base_dir().get_base_dir()
	return executable_dir.path_join("mods")


func discover(path: String) -> String:
	root_path = path
	packs.clear()
	scan_error = ""
	if not DirAccess.dir_exists_absolute(path):
		if FileAccess.file_exists(path):
			scan_error = "Mod location is not a folder: " + path
			return scan_error
		return ""
	var directory := DirAccess.open(path)
	if directory == null:
		scan_error = "Cannot read mod folder: " + path
		return scan_error
	directory.list_dir_begin()
	var entry := directory.get_next()
	while not entry.is_empty():
		if directory.current_is_dir() and not entry.begins_with(".") and entry != "..":
			packs.append(entry)
		entry = directory.get_next()
	directory.list_dir_end()
	packs.sort()
	return ""


func select_pack(name: String) -> String:
	if name.is_empty():
		selected = ""
		textures.clear()
		music = null
		sounds.clear()
		character_overrides.clear()
		changed.emit()
		return ""
	if not packs.has(name):
		return "Mod pack not found: " + name
	var folder := root_path.path_join(name)
	var new_textures := {}
	for image_name in IMAGE_NAMES:
		var path := folder.path_join(image_name + ".png")
		if FileAccess.file_exists(path):
			var image := Image.new()
			var error := image.load(path)
			if error != OK or image.is_empty():
				return "Cannot load PNG: " + path
			new_textures[image_name] = ImageTexture.create_from_image(image)
	var new_music: AudioStreamOggVorbis
	var music_path := folder.path_join("music.ogg")
	if FileAccess.file_exists(music_path):
		new_music = AudioStreamOggVorbis.load_from_file(music_path)
		if new_music == null:
			return "Cannot load Ogg Vorbis music: " + music_path
		new_music.loop = true
	var new_sounds := {}
	for sound_name in SOUND_NAMES:
		var path := folder.path_join(sound_name + ".wav")
		if FileAccess.file_exists(path):
			var sound := AudioStreamWAV.load_from_file(path)
			if sound == null:
				return "Cannot load WAV: " + path
			new_sounds[sound_name] = sound
	var new_characters := {}
	var character_path := folder.path_join("characters.json")
	if FileAccess.file_exists(character_path):
		var file := FileAccess.open(character_path, FileAccess.READ)
		if file == null:
			return "Cannot read character data: " + character_path
		var json := JSON.new()
		if json.parse(file.get_as_text()) != OK or not json.data is Dictionary:
			return "Invalid character JSON: " + character_path
		for id in json.data:
			if not Characters.CHARACTERS.has(id) or not json.data[id] is Dictionary:
				return "Invalid character entry: " + str(id)
			var definition: Dictionary = json.data[id]
			for key in definition:
				var value: Variant = definition[key]
				match key:
					"name", "description":
						if not value is String or value.is_empty() or value.length() > 120:
							return "Invalid %s for %s." % [key, id]
					"color":
						if not value is String or not Color.html_is_valid(value):
							return "Invalid color for %s." % id
					"cooldown":
						if not (value is float or value is int) or not is_finite(float(value)) or value <= 0.0 or value > 60.0:
							return "Invalid cooldown for %s." % id
					"power":
						if not value is String or value not in ["flame", "sonic", "sniper", "wraith"]:
							return "Invalid power for %s." % id
					_:
						return "Unknown character field: " + str(key)
			new_characters[id] = definition
	if new_textures.is_empty() and new_music == null and new_sounds.is_empty() and new_characters.is_empty():
		return "No supported assets found in: " + folder
	selected = name
	textures = new_textures
	music = new_music
	sounds = new_sounds
	character_overrides = new_characters
	changed.emit()
	return ""


func character_data(id: String) -> Dictionary:
	var definition: Dictionary = Characters.CHARACTERS[id].duplicate(true)
	if character_overrides.has(id):
		for key in character_overrides[id]:
			var value: Variant = character_overrides[id][key]
			definition[key] = Color(value) if key == "color" else value
	return definition
