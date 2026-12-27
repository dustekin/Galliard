extends Node

var failures := 0


func _ready() -> void:
	GameSettings.config_path = "user://mods_test_%s.cfg" % Time.get_ticks_usec()
	var original_root: String = GameMods.root_path
	var test_root := ProjectSettings.globalize_path("user://mod_test_" + str(Time.get_ticks_usec()))
	var pack := test_root.path_join("Visual")
	var empty_pack := test_root.path_join("Empty")
	check(DirAccess.make_dir_recursive_absolute(pack) == OK, "Create test pack.")
	check(DirAccess.make_dir_recursive_absolute(empty_pack) == OK, "Create empty test pack.")
	var image := Image.create(2, 2, false, Image.FORMAT_RGBA8)
	image.fill(Color.RED)
	check(image.save_png(pack.path_join("player.png")) == OK, "Create test image.")
	check(GameMods.discover(test_root).is_empty(), "Discover mod folder.")
	check(GameMods.packs == ["Empty", "Visual"], "Pack names are sorted and discovered.")

	var game = load("res://game.tscn").instantiate()
	add_child(game)
	game.select_character("kyle")
	var menu = game.get_node("PauseMenu")
	check(menu.mod_picker.item_count == 3, "Settings lists discovered packs and default.")
	menu._select_mod(2)
	check(GameMods.selected == "Visual", "Selecting a pack applies it.")
	check(GameMods.textures.has("player") and GameMods.textures.size() == 1, "The PNG loads with missing assets using defaults.")
	check(GameMods.music == null and GameAudio.music.stream == GameAudio.default_music, "A visual-only pack keeps the default music.")
	check(GameMods.textures["player"].get_image().get_pixel(0, 0).is_equal_approx(Color.RED), "Loaded texture contains the replacement image.")
	check(image.save_png(pack.path_join("kyle.png")) == OK, "Create character-specific image.")
	check(image.save_png(pack.path_join("enemy.png")) == OK, "Create enemy replacement.")
	check(image.save_png(pack.path_join("boss.png")) == OK, "Create boss replacement.")
	check(GameAudio.default_shot.save_to_wav(pack.path_join("shot.wav")) == OK, "Create sound fixture.")
	var character_file := FileAccess.open(pack.path_join("characters.json"), FileAccess.WRITE)
	character_file.store_string('{"kyle":{"name":"Modded Kyle","power":"sonic","cooldown":2.5,"color":"ff0000"}}')
	character_file.close()
	check(GameMods.select_pack("Visual").is_empty(), "Pack with character and sound overrides loads.")
	check(GameMods.textures.has("kyle"), "Character-specific artwork loads.")
	check(GameMods.textures.has("enemy") and GameMods.textures.has("boss"), "Enemy and boss replacements remain available.")
	check(game.character.name == "Modded Kyle" and game.character.power == "sonic" and game.character.cooldown == 2.5, "Active character updates from pack data.")
	GameAudio.play_shot()
	check(GameAudio.shot_effect.stream == GameMods.sounds["shot"], "Shot playback uses the modded sound.")
	character_file = FileAccess.open(pack.path_join("characters.json"), FileAccess.WRITE)
	character_file.store_string('{"kyle":{"cooldown":-1}}')
	character_file.close()
	check(not GameMods.select_pack("Visual").is_empty(), "Invalid character data is rejected.")
	check(game.character.name == "Modded Kyle" and game.character.cooldown == 2.5, "Invalid pack update leaves active data intact.")
	check(GameMods.select_pack("../Visual") != "", "Unknown pack names are rejected.")
	menu.mod_picker.select(1)
	menu._select_mod(1)
	check(GameMods.selected == "Visual" and menu.mod_picker.selected == 2, "A failed selection preserves the active pack and restores the picker.")
	check(not menu.status.text.is_empty(), "A failed selection is shown to the player.")
	menu._select_mod(0)
	check(GameMods.selected.is_empty() and GameMods.textures.is_empty(), "Default selection restores built-in assets.")
	check(game.character.name == "Killer Kyle" and GameMods.sounds.is_empty(), "Default selection restores character and sound data.")
	check(not GameMods.discover(pack.path_join("player.png")).is_empty(), "A file in place of the mod folder is reported.")
	game.set_paused(true)
	check(menu.status.text == GameMods.scan_error and not menu.status.text.is_empty(), "A discovery error is visible in settings.")
	game.set_paused(false)
	check(GameMods.discover(test_root.path_join("missing")).is_empty() and GameMods.packs.is_empty(), "A missing mod folder is optional.")

	game.queue_free()
	check(GameMods.select_pack("").is_empty(), "Reset test selection.")
	check(GameMods.discover(original_root).is_empty(), "Restore original mod discovery.")
	check(DirAccess.remove_absolute(pack.path_join("player.png")) == OK, "Remove test image.")
	check(DirAccess.remove_absolute(pack.path_join("kyle.png")) == OK, "Remove character test image.")
	check(DirAccess.remove_absolute(pack.path_join("enemy.png")) == OK, "Remove enemy test image.")
	check(DirAccess.remove_absolute(pack.path_join("boss.png")) == OK, "Remove boss test image.")
	check(DirAccess.remove_absolute(pack.path_join("shot.wav")) == OK, "Remove sound fixture.")
	check(DirAccess.remove_absolute(pack.path_join("characters.json")) == OK, "Remove character fixture.")
	check(DirAccess.remove_absolute(pack) == OK, "Remove test pack.")
	check(DirAccess.remove_absolute(empty_pack) == OK, "Remove empty test pack.")
	check(DirAccess.remove_absolute(test_root) == OK, "Remove test folder.")
	if FileAccess.file_exists(GameSettings.config_path):
		check(DirAccess.remove_absolute(ProjectSettings.globalize_path(GameSettings.config_path)) == OK, "Remove test settings.")
	GameAudio.music.stop()
	GameAudio.shot_effect.stop()
	await get_tree().create_timer(0.5).timeout
	if failures == 0:
		print("Mod checks passed.")
	get_tree().quit(1 if failures else 0)


func check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		printerr("FAIL: " + message)
