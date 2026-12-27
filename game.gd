extends Node2D

const Characters = preload("res://characters.gd")
const Levels = preload("res://levels.gd")
const DEFAULT_BACKGROUND = preload("res://assets/background.png")
const DEFAULT_CHARACTERS = preload("res://assets/werewolves.png")
const DEFAULT_ENEMIES = preload("res://assets/enemies.png")
const CHARACTER_COLUMNS := {"kyle": 0, "johnny": 1, "shanny": 2, "santiago": 3}
const ARENA := Vector2(960, 640)
const PLAYER_SPEED := 190.0
const RUN_MULTIPLIER := 1.65
const MAX_STAMINA := 100.0
const MAX_HEALTH := 100.0

var player := ARENA / 2.0
var health := MAX_HEALTH
var stamina := MAX_STAMINA
var max_health := MAX_HEALTH
var max_stamina := MAX_STAMINA
var damage_multiplier := 1.0
var level_index := 0
var elapsed := 0.0
var spawn_timer := 0.0
var shot_timer := 0.0
var power_timer := 0.0
var boss_shot_timer := 0.0
var boss_spawned := false
var state := "selecting"
var paused := false
var character: Dictionary = {}
var character_id := ""
var enemies: Array[Dictionary] = []
var shots: Array[Dictionary] = []
var enemy_shots: Array[Dictionary] = []
var lasers: Array[Dictionary] = []
var random := RandomNumberGenerator.new()


func _ready() -> void:
	random.randomize()
	GameMods.changed.connect(_on_mod_changed)
	_show_character_selection()


func _on_mod_changed() -> void:
	if not character_id.is_empty():
		character = GameMods.character_data(character_id)
	queue_redraw()


func _show_character_selection() -> void:
	var layer := CanvasLayer.new()
	layer.name = "CharacterSelection"
	add_child(layer)
	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.offset_left = -250
	panel.offset_right = 250
	panel.offset_top = -220
	panel.offset_bottom = 220
	layer.add_child(panel)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 16)
	panel.add_child(margin)
	var list := VBoxContainer.new()
	margin.add_child(list)
	var title := Label.new()
	title.text = "Choose your werewolf"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	list.add_child(title)
	for id in Characters.CHARACTERS:
		var definition: Dictionary = GameMods.character_data(id)
		var button := Button.new()
		button.text = "%s\n%s" % [definition.name, definition.description]
		button.size_flags_vertical = Control.SIZE_EXPAND_FILL
		button.pressed.connect(select_character.bind(id))
		list.add_child(button)


func select_character(id: String) -> void:
	if state != "selecting" or not Characters.CHARACTERS.has(id):
		push_error("Cannot select character: %s" % id)
		return
	character_id = id
	character = GameMods.character_data(id)
	state = "playing"
	$CharacterSelection.queue_free()
	queue_redraw()


func _process(delta: float) -> void:
	if paused:
		return
	if state in ["selecting", "upgrade"]:
		return
	if state != "playing":
		if Input.is_key_pressed(KEY_R):
			get_tree().reload_current_scene()
		return

	elapsed += delta
	shot_timer = maxf(0.0, shot_timer - delta)
	power_timer = maxf(0.0, power_timer - delta)
	_move_player(delta)
	_attack()
	_spawn_enemies(delta)
	_update_shots(delta)
	_update_lasers(delta)
	_update_enemies(delta)
	queue_redraw()


func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		if state == "playing":
			set_paused(not paused)
		get_viewport().set_input_as_handled()


func set_paused(value: bool) -> void:
	paused = value
	$PauseMenu.set_menu_visible(value)


func _move_player(delta: float) -> void:
	var direction := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var running := Input.is_action_pressed("run") and direction != Vector2.ZERO and stamina > 0.0
	stamina = clampf(stamina + (-35.0 if running else 20.0) * delta, 0.0, max_stamina)
	player += direction * PLAYER_SPEED * (RUN_MULTIPLIER if running else 1.0) * delta
	player = player.clamp(Vector2(15, 15), ARENA - Vector2(15, 15))


func _attack() -> void:
	var direction := (get_global_mouse_position() - player).normalized()
	if Input.is_action_pressed("attack") and shot_timer <= 0.0:
		if direction != Vector2.ZERO:
			shots.append({"position": player, "velocity": direction * 500.0, "damage": 10.0})
			GameAudio.play_shot()
			shot_timer = 0.18
	if Input.is_action_pressed("power") and power_timer <= 0.0:
		_activate_power(direction)


func _activate_power(direction: Vector2) -> void:
	if direction == Vector2.ZERO:
		direction = Vector2.RIGHT
	match character.power:
		"flame":
			for angle in [-0.3, -0.15, 0.0, 0.15, 0.3]:
				shots.append({"position": player, "velocity": direction.rotated(angle) * 360.0, "damage": 22.0})
		"sonic":
			for enemy in enemies:
				var offset: Vector2 = enemy.position - player
				if offset.length() < 150.0:
					enemy.health -= 35.0 * damage_multiplier
					enemy.position += offset.normalized() * 65.0
		"sniper":
			shots.append({"position": player, "velocity": direction * 850.0, "damage": 100.0})
		"wraith":
			for angle in [-0.5, 0.0, 0.5]:
				shots.append({"position": player, "velocity": direction.rotated(angle) * 200.0, "damage": 30.0, "seeking": true, "lifetime": 5.0})
		_:
			push_error("Unknown power: %s" % character.power)
			return
	GameAudio.play_power(character.power)
	power_timer = character.cooldown


func _spawn_enemies(delta: float) -> void:
	if elapsed >= Levels.LEVELS[level_index].duration:
		if not boss_spawned:
			var boss_count: int = Levels.LEVELS[level_index].bosses
			for index in boss_count:
				var x := ARENA.x * float(index + 1) / float(boss_count + 1)
				var pattern: String = ["radial", "pursuit", "laser"][index] if boss_count == 3 else Levels.LEVELS[level_index].pattern
				enemies.append({"position": Vector2(x, 40.0), "health": 500.0 if boss_count == 1 else 250.0, "boss": true, "pattern": pattern})
			boss_spawned = true
		return
	spawn_timer -= delta
	if spawn_timer <= 0.0:
		var edge := random.randi_range(0, 3)
		var position := Vector2(random.randf_range(0.0, ARENA.x), random.randf_range(0.0, ARENA.y))
		if edge == 0:
			position.x = 0
		elif edge == 1:
			position.x = ARENA.x
		elif edge == 2:
			position.y = 0
		else:
			position.y = ARENA.y
		enemies.append({"position": position, "health": 20.0, "boss": false})
		spawn_timer = maxf(0.3, 1.1 - elapsed / 180.0 - float(level_index) * 0.08)


func _update_shots(delta: float) -> void:
	for index in range(shots.size() - 1, -1, -1):
		var shot: Dictionary = shots[index]
		if shot.get("seeking", false):
			shot.lifetime -= delta
			if shot.lifetime <= 0.0:
				shots.remove_at(index)
				continue
			var nearest: Dictionary = {}
			var distance := INF
			for enemy in enemies:
				var candidate_distance: float = shot.position.distance_squared_to(enemy.position)
				if enemy.health > 0.0 and candidate_distance < distance:
					nearest = enemy
					distance = candidate_distance
			if not nearest.is_empty():
				shot.velocity = (nearest.position - shot.position).normalized() * 200.0
		shot.position += shot.velocity * delta
		var hit := false
		for enemy in enemies:
			var radius := 30.0 if enemy.boss else 12.0
			if enemy.health > 0.0 and shot.position.distance_to(enemy.position) < radius + 4.0:
				enemy.health -= shot.damage * damage_multiplier
				hit = true
				break
		if hit or not Rect2(Vector2.ZERO, ARENA).has_point(shot.position):
			shots.remove_at(index)
	for index in range(enemy_shots.size() - 1, -1, -1):
		var shot: Dictionary = enemy_shots[index]
		if shot.get("seeking", false):
			shot.velocity = (player - shot.position).normalized() * 95.0
		shot.position += shot.velocity * delta
		if shot.position.distance_to(player) < 16.0:
			health -= 8.0
			enemy_shots.remove_at(index)
		elif not Rect2(Vector2.ZERO, ARENA).has_point(shot.position):
			enemy_shots.remove_at(index)


func _update_enemies(delta: float) -> void:
	boss_shot_timer -= delta
	var fire_bosses := boss_shot_timer <= 0.0
	var boss_defeated := false
	for index in range(enemies.size() - 1, -1, -1):
		var enemy: Dictionary = enemies[index]
		if enemy.health <= 0.0:
			if enemy.boss:
				boss_defeated = true
			enemies.remove_at(index)
			continue
		var radius := 30.0 if enemy.boss else 12.0
		enemy.position += (player - enemy.position).normalized() * (42.0 if enemy.boss else 70.0) * delta
		if enemy.position.distance_to(player) < radius + 12.0:
			health -= (20.0 if enemy.boss else 12.0) * delta
		if enemy.boss and fire_bosses:
			_fire_boss_pattern(enemy.position, enemy.get("pattern", Levels.LEVELS[level_index].pattern))
	if fire_bosses:
		boss_shot_timer = 1.5
	if health <= 0.0:
		health = 0.0
		state = "lost"
	elif boss_defeated and not enemies.any(func(enemy): return enemy.boss):
		if level_index == Levels.LEVELS.size() - 1:
			state = "won"
		else:
			state = "upgrade"
			_show_upgrades()


func _fire_boss_pattern(origin: Vector2, pattern: String) -> void:
	match pattern:
		"radial", "mixed":
			for bullet in 12:
				var angle := TAU * float(bullet) / 12.0
				enemy_shots.append({"position": origin, "velocity": Vector2.from_angle(angle) * 130.0})
			if pattern == "mixed":
				enemy_shots.append({"position": origin, "velocity": Vector2.DOWN * 95.0, "seeking": true})
		"pursuit":
			for angle in [-0.3, 0.0, 0.3]:
				enemy_shots.append({"position": origin, "velocity": (player - origin).normalized().rotated(angle) * 95.0, "seeking": true})
		"wall":
			var gap := random.randi_range(1, 8)
			for column in 10:
				if column != gap:
					enemy_shots.append({"position": Vector2(48 + column * 96, 0), "velocity": Vector2.DOWN * 110.0})
		"curtain":
			var gap := random.randi_range(1, 14)
			for column in 16:
				if absi(column - gap) > 1:
					enemy_shots.append({"position": Vector2(30 + column * 60, 0), "velocity": Vector2.DOWN * 90.0})
		"laser":
			lasers.append({"x": player.x, "age": 0.0})


func _update_lasers(delta: float) -> void:
	for index in range(lasers.size() - 1, -1, -1):
		var laser: Dictionary = lasers[index]
		laser.age += delta
		if laser.age >= 1.6:
			lasers.remove_at(index)
		elif laser.age >= 0.9 and absf(player.x - laser.x) < 14.0:
			health -= 30.0 * delta


func _show_upgrades() -> void:
	var layer := CanvasLayer.new()
	layer.name = "UpgradeSelection"
	add_child(layer)
	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.offset_left = -200
	panel.offset_right = 200
	panel.offset_top = -150
	panel.offset_bottom = 150
	layer.add_child(panel)
	var list := VBoxContainer.new()
	panel.add_child(list)
	var title := Label.new()
	title.text = "Level cleared - choose an upgrade"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	list.add_child(title)
	for option in [
		{"id": "health", "label": "Vitality: +25 maximum health and heal 25"},
		{"id": "stamina", "label": "Endurance: +25 maximum stamina"},
		{"id": "damage", "label": "Power: +25% damage"},
	]:
		var button := Button.new()
		button.text = option.label
		button.size_flags_vertical = Control.SIZE_EXPAND_FILL
		button.pressed.connect(choose_upgrade.bind(option.id))
		list.add_child(button)


func choose_upgrade(upgrade: String) -> void:
	if state != "upgrade":
		push_error("Cannot choose an upgrade outside the upgrade screen.")
		return
	match upgrade:
		"health":
			max_health += 25.0
			health = minf(health + 25.0, max_health)
		"stamina":
			max_stamina += 25.0
			stamina = max_stamina
		"damage":
			damage_multiplier += 0.25
		_:
			push_error("Unknown upgrade: %s" % upgrade)
			return
	$UpgradeSelection.queue_free()
	level_index += 1
	elapsed = 0.0
	boss_spawned = false
	spawn_timer = 0.0
	boss_shot_timer = 0.0
	shots.clear()
	enemy_shots.clear()
	lasers.clear()
	enemies.clear()
	state = "playing"
	queue_redraw()


func _draw() -> void:
	var background: Texture2D = GameMods.textures.get("background", DEFAULT_BACKGROUND)
	draw_texture_rect(background, Rect2(Vector2.ZERO, ARENA), false)
	var player_kind := character_id if GameMods.textures.has(character_id) else "player"
	if GameMods.textures.has(player_kind) or character_id.is_empty():
		_draw_entity(player_kind, player, 12.0, character.get("color", Color("d95555")))
	else:
		var cell_width := float(DEFAULT_CHARACTERS.get_width()) / 4.0
		var source := Rect2(CHARACTER_COLUMNS[character_id] * cell_width, 0, cell_width, DEFAULT_CHARACTERS.get_height())
		draw_texture_rect_region(DEFAULT_CHARACTERS, Rect2(player - Vector2(24, 36), Vector2(48, 72)), source)
	for enemy in enemies:
		_draw_enemy(enemy)
	for shot in shots:
		draw_circle(shot.position, 4.0, Color("ffe6a3"))
	for shot in enemy_shots:
		draw_circle(shot.position, 5.0, Color("eb76bc"))
	for laser in lasers:
		var color := Color("fb75cc") if laser.age >= 0.9 else Color(1.0, 0.4, 0.7, 0.35)
		draw_line(Vector2(laser.x, 0), Vector2(laser.x, ARENA.y), color, 24.0 if laser.age >= 0.9 else 4.0)
	var font := ThemeDB.fallback_font
	var duration: float = Levels.LEVELS[level_index].duration
	var status := "L%d %s  Health: %d   Stamina: %d   Time: %d / %d   Power: %.1f" % [level_index + 1, character.get("name", ""), health, stamina, minf(elapsed, duration), duration, power_timer]
	draw_string(font, Vector2(16, 25), status, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color.WHITE)
	draw_string(font, Vector2(16, 50), "Esc: pause / settings", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color.WHITE)
	if state in ["won", "lost"]:
		var message := "Campaign complete!" if state == "won" else "You fell."
		draw_string(font, Vector2(330, 310), message + " Press R to restart.", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color.WHITE)


func _draw_entity(kind: String, position: Vector2, radius: float, color: Color) -> void:
	var texture: Texture2D = GameMods.textures.get(kind)
	if texture:
		draw_texture_rect(texture, Rect2(position - Vector2.ONE * radius, Vector2.ONE * radius * 2.0), false)
	else:
		draw_circle(position, radius, color)


func _draw_enemy(enemy: Dictionary) -> void:
	var kind := "boss" if enemy.boss else "enemy"
	var radius := 30.0 if enemy.boss else 12.0
	if GameMods.textures.has(kind):
		_draw_entity(kind, enemy.position, radius, Color.WHITE)
	else:
		var half_width := float(DEFAULT_ENEMIES.get_width()) / 2.0
		var source := Rect2(half_width if enemy.boss else 0.0, 0, half_width, DEFAULT_ENEMIES.get_height())
		var size := Vector2(110, 125) if enemy.boss else Vector2(48, 62)
		draw_texture_rect_region(DEFAULT_ENEMIES, Rect2(enemy.position - size / 2.0, size), source)
