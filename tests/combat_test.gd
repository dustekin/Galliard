extends Node

const GameScene = preload("res://game.tscn")

var failures := 0


func _ready() -> void:
	GameSettings.config_path = "user://combat_test_%s.cfg" % Time.get_ticks_usec()
	var game = GameScene.instantiate()
	add_child(game)

	check(GameAudio.music.playing and GameAudio.music.bus == "Music", "The music loop plays through the music bus.")
	check(GameAudio.effects.bus == "SFX" and GameAudio.power_sounds.size() == 4, "Each power has a sound on the effects bus.")
	check(game.state == "selecting", "The game starts with character selection.")
	game._process(2.0)
	check(game.elapsed == 0.0, "The timer does not run during character selection.")
	var selection_buttons: Array[Node] = game.get_node("CharacterSelection").find_children("*", "Button", true, false)
	check(selection_buttons.size() == 4, "All four characters can be selected.")
	if selection_buttons.size() == 4:
		selection_buttons[0].pressed.emit()
	check(game.state == "playing" and game.character.name == "Killer Kyle", "Selecting a character starts the game.")

	var start_time: float = game.elapsed
	game.set_paused(true)
	game._process(2.0)
	check(game.elapsed == start_time, "The survival timer stops while paused.")
	check(game.get_node("PauseMenu").panel.visible, "Pause opens the settings menu.")
	game.set_paused(false)
	check(not game.get_node("PauseMenu").panel.visible, "Resuming closes the settings menu.")
	var menu = game.get_node("PauseMenu")
	var sliders: Array[Node] = menu.panel.find_children("*", "HSlider", true, false)
	check(sliders.size() == 2, "Music and effects have separate volume controls.")
	if sliders.size() == 2:
		sliders[0].value = 0.4
		check(is_equal_approx(AudioServer.get_bus_volume_linear(AudioServer.get_bus_index("Music")), 0.4), "Music volume changes its own bus.")
		check(is_equal_approx(AudioServer.get_bus_volume_linear(AudioServer.get_bus_index("SFX")), 1.0), "Music volume does not change effects volume.")
		sliders[0].value = 1.0

	var event := InputEventKey.new()
	event.physical_keycode = KEY_E
	check(GameSettings.rebind("move_up", event) == "", "A free key can be assigned.")
	check(InputMap.action_has_event("move_up", event), "The assigned key is active.")
	event.physical_keycode = KEY_KP_8
	check(InputMap.action_has_event("move_up", event), "Rebinding preserves keypad movement.")
	check(GameSettings.rebind("move_up", event) == "", "A keypad alternative can become the primary binding.")
	check(InputMap.action_has_event("move_up", event), "Promoting a keypad binding does not remove it.")
	event.physical_keycode = KEY_D
	check(not GameSettings.rebind("move_up", event).is_empty(), "A conflicting key is rejected.")
	event.physical_keycode = KEY_ESCAPE
	check(not GameSettings.rebind("move_up", event).is_empty(), "Escape remains reserved.")
	var mouse := InputEventMouseButton.new()
	mouse.button_index = MOUSE_BUTTON_RIGHT
	check(not GameSettings.rebind("attack", mouse).is_empty(), "A conflicting mouse button is rejected.")
	GameSettings.reset_bindings()
	event.physical_keycode = KEY_W
	check(InputMap.action_has_event("move_up", event), "Reset restores the original key.")

	var start_position: Vector2 = game.player
	Input.action_press("move_up")
	game._move_player(0.1)
	Input.action_release("move_up")
	check(game.player.y < start_position.y, "The mapped movement action moves the player.")

	game.set_paused(true)
	menu._start_capture("move_up")
	event.keycode = KEY_ESCAPE
	event.pressed = true
	menu._input(event)
	check(menu.capturing.is_empty(), "Escape cancels control capture.")
	check(game.paused, "Cancelling control capture does not resume the game.")
	game.set_paused(false)

	game.shots.clear()
	game._activate_power(Vector2.RIGHT)
	check(game.shots.size() == 5 and game.power_timer > 0.0, "Kyle fires a flame burst and enters cooldown.")
	game.shots.clear()
	game.character = game.Characters.CHARACTERS["johnny"]
	game.enemies.append({"position": game.player + Vector2(30, 0), "health": 100.0, "boss": false})
	game.enemies.append({"position": game.player + Vector2(200, 0), "health": 100.0, "boss": false})
	game._activate_power(Vector2.RIGHT)
	check(game.enemies[0].health == 65.0 and game.enemies[0].position.x > game.player.x + 30.0, "Johnny's sonic power damages and pushes nearby enemies.")
	check(game.enemies[1].health == 100.0, "Johnny's sonic power does not hit distant enemies.")
	game.enemies.clear()
	game.character = game.Characters.CHARACTERS["shanny"]
	game._activate_power(Vector2.RIGHT)
	check(game.shots.size() == 1 and game.shots[0].damage == 100.0, "Shanny fires a high-damage sniper shot.")
	game.shots.clear()
	game.character = game.Characters.CHARACTERS["santiago"]
	game.enemies.append({"position": game.player + Vector2(0, -100), "health": 100.0, "boss": false})
	game._activate_power(Vector2.RIGHT)
	check(game.shots.size() == 3, "Santiago summons three wraiths.")
	game._update_shots(0.1)
	check(game.shots[1].velocity.y < 0.0, "Wraiths seek the nearest living enemy.")
	game.enemies.clear()
	game._update_shots(5.1)
	check(game.shots.is_empty(), "Wraiths expire without a target.")
	game.character = game.Characters.CHARACTERS["kyle"]
	game.damage_multiplier = 1.25
	game.enemies.append({"position": game.player + Vector2(30, 0), "health": 100.0, "boss": false})
	game.shots.append({"position": game.player + Vector2(30, 0), "velocity": Vector2.ZERO, "damage": 20.0})
	game._update_shots(0.01)
	check(game.enemies[0].health == 75.0 and game.shots.is_empty(), "Projectiles apply upgraded damage and disappear on impact.")
	game.enemies.clear()
	game.damage_multiplier = 1.0

	game.elapsed = game.Levels.LEVELS[0].duration - 0.01
	game.spawn_timer = 100.0
	game._spawn_enemies(0.01)
	check(not game.boss_spawned, "Boss must not appear before the survival timer.")
	game.elapsed = game.Levels.LEVELS[0].duration
	game._spawn_enemies(0.01)
	check(game.boss_spawned and game.enemies.size() == 1, "Boss appears at two minutes.")
	game._spawn_enemies(0.01)
	check(game.enemies.size() == 1, "Boss spawns only once.")

	game.boss_shot_timer = 0.0
	game._update_enemies(0.01)
	check(game.enemy_shots.size() == 12, "Boss fires a twelve-bullet wave.")
	game.enemy_shots.clear()
	game.enemies[0].health = 0.0
	game._update_enemies(0.01)
	check(game.state == "upgrade", "Defeating the first boss opens upgrade selection.")
	var old_damage: float = game.damage_multiplier
	game.get_node("UpgradeSelection").find_children("*", "Button", true, false)[2].pressed.emit()
	check(game.state == "playing" and game.level_index == 1, "Choosing an upgrade starts the next stage.")
	check(game.damage_multiplier == old_damage + 0.25, "The damage upgrade persists into the next stage.")
	check(game.elapsed == 0.0 and game.enemies.is_empty() and not game.boss_spawned, "The next stage starts with a fresh timer and empty arena.")

	var durations := [120.0, 240.0, 360.0, 480.0, 600.0, 720.0]
	for stage in durations.size():
		check(game.Levels.LEVELS[stage].duration == durations[stage], "Each level has the specified survival duration.")
		game.level_index = stage
		game.enemy_shots.clear()
		game.lasers.clear()
		game._fire_boss_pattern(Vector2(400, 200), game.Levels.LEVELS[stage].pattern)
		match stage:
			0:
				check(game.enemy_shots.size() == 12, "Level one fires a radial wave.")
			1:
				check(game.enemy_shots.size() == 3 and game.enemy_shots[0].seeking, "Level two fires pursuing bullets.")
			2:
				check(game.enemy_shots.size() == 9, "Level three fires a wall with a gap.")
			3:
				check(game.enemy_shots.size() >= 13, "Level four fires a bullet curtain.")
			4:
				check(game.lasers.size() == 1, "Level five telegraphs a laser.")
				var before_laser: float = game.health
				game._update_lasers(0.5)
				check(game.health == before_laser, "The laser does not damage during its warning.")
				game._update_lasers(0.5)
				check(game.health < before_laser, "The active laser damages a player in its path.")
			5:
				check(game.enemy_shots.size() == 13 and game.enemy_shots[12].seeking, "Level six combines radial and pursuing attacks.")

	game.enemy_shots.clear()
	game.lasers.clear()
	game.enemies.clear()
	game.boss_spawned = false
	game.elapsed = game.Levels.LEVELS[5].duration
	game._spawn_enemies(0.01)
	check(game.enemies.size() == 3, "The final stage spawns three mini-bosses.")
	check(game.enemies[0].pattern == "radial" and game.enemies[1].pattern == "pursuit" and game.enemies[2].pattern == "laser", "Final mini-bosses have distinct attack patterns.")
	game.boss_shot_timer = 0.0
	game._update_enemies(0.01)
	check(game.enemy_shots.size() == 15 and game.lasers.size() == 1, "Each final mini-boss fires its own pattern.")
	game.enemies[0].health = 0.0
	game._update_enemies(0.01)
	check(game.state == "playing", "Defeating one mini-boss does not end the campaign.")
	for enemy in game.enemies:
		enemy.health = 0.0
	game._update_enemies(0.01)
	check(game.state == "won", "Defeating every final mini-boss wins the campaign.")

	game.state = "playing"
	game.health = 1.0
	game.enemy_shots.append({"position": game.player, "velocity": Vector2.ZERO})
	game._update_shots(0.01)
	game._update_enemies(0.01)
	check(game.state == "lost" and game.health == 0.0, "A lethal bullet ends the game.")

	var campaign = GameScene.instantiate()
	add_child(campaign)
	campaign.select_character("johnny")
	for stage in range(5):
		campaign.elapsed = campaign.Levels.LEVELS[stage].duration
		campaign._spawn_enemies(0.01)
		check(campaign.boss_spawned, "Each stage spawns its boss on time.")
		for enemy in campaign.enemies:
			enemy.health = 0.0
		campaign._update_enemies(0.01)
		check(campaign.state == "upgrade", "Each non-final boss leads to an upgrade.")
		var before_time: float = campaign.elapsed
		campaign._process(2.0)
		check(campaign.elapsed == before_time, "The timer stops during upgrade selection.")
		var previous_health: float = campaign.max_health
		var previous_stamina: float = campaign.max_stamina
		campaign.choose_upgrade("health" if stage % 2 == 0 else "stamina")
		if stage % 2 == 0:
			check(campaign.max_health == previous_health + 25.0, "Vitality upgrades increase maximum health.")
		else:
			check(campaign.max_stamina == previous_stamina + 25.0, "Endurance upgrades increase maximum stamina.")
		check(campaign.level_index == stage + 1 and campaign.state == "playing", "Upgrade selection advances exactly one stage.")
		await get_tree().process_frame
	campaign.queue_free()
	game.queue_free()
	if FileAccess.file_exists(GameSettings.config_path):
		check(DirAccess.remove_absolute(ProjectSettings.globalize_path(GameSettings.config_path)) == OK, "Remove test settings.")
	GameAudio.music.stop()
	GameAudio.effects.stop()
	await get_tree().create_timer(0.5).timeout
	if failures == 0:
		print("Combat checks passed.")
	get_tree().quit(1 if failures else 0)


func check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		printerr("FAIL: " + message)
