extends Node2D

const TILE := 30.0
const PLAYER_STEP := 0.120
const ENEMY_STEPS := [0.133, 0.200, 0.200]
const HUNT_DURATION := 8.0
const SPEED_DURATION := 3.0
const SAFE_START_DURATION := 3.0
const RESPAWN_TIME := 6.0

const LEVEL_MAP := [
 [1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1],
 [1,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,1],
 [1,0,1,1,0,1,1,1,0,1,0,1,1,1,0,1,1,0,1],
 [1,4,1,1,0,1,1,1,0,1,0,1,1,1,0,1,1,4,1],
 [1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1],
 [1,0,1,1,0,1,0,1,1,1,1,1,0,1,0,1,1,0,1],
 [1,0,0,0,0,1,0,0,0,1,0,0,0,1,0,0,0,0,1],
 [1,1,1,1,0,1,1,1,2,1,2,1,1,1,0,1,1,1,1],
 [1,0,0,0,0,1,2,2,2,2,2,2,2,1,0,0,0,0,1],
 [1,1,1,1,0,1,2,1,1,1,1,1,2,1,0,1,1,1,1],
 [1,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,1],
 [1,0,1,1,0,1,1,1,0,1,0,1,1,1,0,1,1,0,1],
 [1,0,0,1,0,0,0,0,0,0,0,0,0,0,0,1,0,0,1],
 [1,4,0,1,0,1,0,1,1,1,1,1,0,1,0,1,0,4,1],
 [1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1]
]

const SPAWN_PLAYER := Vector2i(9, 7)
const SPAWN_ENEMIES := [Vector2i(1, 1), Vector2i(17, 1), Vector2i(1, 13)]
const ASSET_BASE := "res://assets/"

var map_data: Array = []
var player_cell := SPAWN_PLAYER
var player_dir := Vector2i.ZERO
var queued_dir := Vector2i.ZERO
var enemies: Array[Dictionary] = []
var coins_left := 0
var score := 0
var player_clock := 0.0
var enemy_clocks := [0.0, 0.0, 0.0]
var elapsed := 0.0
var hunt_until := 0.0
var speed_until := 0.0
var hunt_music_active := false
var kills_this_hunt := 0
var vodka_respawn_at: Array[float] = []
var safe_until := 0.0
var enemy_respawn_at := [-1.0, -1.0, -1.0]
var game_state := "intro"
var message := "СОБЕРИ ВСЕ МОНЕТКИ — 3000 ОЧКОВ"
var touch_origin := Vector2.ZERO
var textures: Dictionary = {}
var sounds: Dictionary = {}
var bg_player: AudioStreamPlayer
var sfx_player: AudioStreamPlayer
var vodka_player: AudioStreamPlayer

func _ready() -> void:
	_load_assets()
	bg_player = AudioStreamPlayer.new()
	add_child(bg_player)
	sfx_player = AudioStreamPlayer.new()
	add_child(sfx_player)
	vodka_player = AudioStreamPlayer.new()
	add_child(vodka_player)
	_reset_level()
	game_state = "intro"
	set_process(true)
	queue_redraw()

func _load_assets() -> void:
	for file in ["hero.png", "enemy1.png", "enemy2.png", "enemy3.png", "vodka.png", "brick_wall.jpg", "menu_bg.jpg"]:
		var path: String = ASSET_BASE + file
		if ResourceLoader.exists(path):
			textures[file] = load(path)
	for file in ["bgMusic.mp3", "huntMusic.mp3", "eat.mp3", "vodka.mp3", "booster_vodka.mp3", "death.mp3", "win.mp3"]:
		var path: String = ASSET_BASE + file
		if ResourceLoader.exists(path):
			sounds[file] = load(path)

func _reset_level() -> void:
	map_data = LEVEL_MAP.duplicate(true)
	player_cell = SPAWN_PLAYER
	player_dir = Vector2i.ZERO
	queued_dir = Vector2i.ZERO
	enemies.clear()
	for i in range(SPAWN_ENEMIES.size()):
		enemies.append({"cell": SPAWN_ENEMIES[i], "index": i, "active": true})
	coins_left = 0
	for row in map_data:
		for tile in row:
			if tile == 0:
				coins_left += 1
	score = 0
	elapsed = 0.0
	player_clock = 0.0
	enemy_clocks = [0.0, 0.0, 0.0]
	hunt_until = 0.0
	hunt_music_active = false
	speed_until = 0.0
	kills_this_hunt = 0
	vodka_respawn_at.clear()
	safe_until = SAFE_START_DURATION
	enemy_respawn_at = [-1.0, -1.0, -1.0]
	game_state = "playing"
	message = "СОБЕРИ ВСЕ МОНЕТКИ"
	_play_music("bgMusic.mp3")
	queue_redraw()

func _process(delta: float) -> void:
	if game_state != "playing":
		queue_redraw()
		return
	elapsed += delta
	if hunt_until > 0.0 and elapsed >= hunt_until:
		hunt_until = 0.0
		hunt_music_active = false
		_play_music("bgMusic.mp3")
	player_clock += delta
	for i in range(3):
		enemy_clocks[i] += delta
	if player_clock >= PLAYER_STEP * (0.90 if elapsed < speed_until else 1.0):
		player_clock = 0.0
		_move_player()
	for i in range(vodka_respawn_at.size() - 1, -1, -1):
		if elapsed >= vodka_respawn_at[i]:
			var spawn_cell: Vector2i = [Vector2i(1, 3), Vector2i(17, 3), Vector2i(1, 13), Vector2i(17, 13)][i % 4]
			map_data[spawn_cell.y][spawn_cell.x] = 4
			vodka_respawn_at.remove_at(i)
	for i in range(3):
		var delay: float = ENEMY_STEPS[i]
		if enemy_clocks[i] >= delay:
			enemy_clocks[i] = 0.0
			_move_enemy(i)
	if elapsed >= safe_until and safe_until > 0.0:
		safe_until = 0.0
	_check_contacts()
	queue_redraw()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_UP, KEY_W: queued_dir = Vector2i.UP
			KEY_DOWN, KEY_S: queued_dir = Vector2i.DOWN
			KEY_LEFT, KEY_A: queued_dir = Vector2i.LEFT
			KEY_RIGHT, KEY_D: queued_dir = Vector2i.RIGHT
			KEY_ESCAPE, KEY_SPACE:
				if game_state == "intro" or game_state == "won" or game_state == "lost":
					_reset_level()
				else:
					game_state = "paused" if game_state == "playing" else "playing"
				queue_redraw()
	elif event is InputEventScreenTouch:
		if event.pressed:
			touch_origin = event.position
		else:
			var swipe := event.position - touch_origin
			if swipe.length() > 18.0:
				if absf(swipe.x) > absf(swipe.y):
					queued_dir = Vector2i.RIGHT if swipe.x > 0 else Vector2i.LEFT
				else:
					queued_dir = Vector2i.DOWN if swipe.y > 0 else Vector2i.UP
			elif game_state != "playing":
				_reset_level()
	elif event is InputEventScreenDrag:
		var swipe := event.position - touch_origin
		if swipe.length() > 24.0:
			if absf(swipe.x) > absf(swipe.y):
				queued_dir = Vector2i.RIGHT if swipe.x > 0 else Vector2i.LEFT
			else:
				queued_dir = Vector2i.DOWN if swipe.y > 0 else Vector2i.UP
			touch_origin = event.position

func _can_walk(cell: Vector2i) -> bool:
	if cell.x < 0 or cell.y < 0 or cell.y >= map_data.size() or cell.x >= map_data[0].size():
		return false
	return map_data[cell.y][cell.x] != 1

func _move_player() -> void:
	if queued_dir != Vector2i.ZERO and _can_walk(player_cell + queued_dir):
		player_dir = queued_dir
	if player_dir == Vector2i.ZERO:
		return
	var target := player_cell + player_dir
	if not _can_walk(target):
		return
	player_cell = target
	var tile: int = map_data[target.y][target.x]
	if tile == 0:
		map_data[target.y][target.x] = 2
		coins_left -= 1
		score += 10
		_play_sfx("eat.mp3")
	elif tile == 4:
		map_data[target.y][target.x] = 2
		score += 50
		hunt_until = elapsed + HUNT_DURATION
		speed_until = elapsed + SPEED_DURATION
		kills_this_hunt = 0
		if not hunt_music_active:
			_play_music("huntMusic.mp3")
			hunt_music_active = true
		vodka_respawn_at.append(elapsed + 12.0)
		_play_sfx("booster_vodka.mp3")
	elif tile == 2:
		# The special central floor remains walkable and has no coin.
		pass
	if coins_left <= 0 and score >= 3000:
		game_state = "won"
		message = "ТЫ НАКОПИЛ НА ТАКСИ!"
		_play_sfx("win.mp3")
	_check_contacts()

func _move_enemy(index: int) -> void:
	if elapsed < safe_until:
		return
	if enemy_respawn_at[index] >= 0.0:
		if elapsed >= enemy_respawn_at[index]:
			enemies[index]["cell"] = SPAWN_ENEMIES[index]
			enemies[index]["active"] = true
			enemy_respawn_at[index] = -1.0
		return
	var enemy_cell: Vector2i = enemies[index]["cell"]
	var choices := [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]
	var best := enemy_cell
	var best_distance := 999999
	for direction in choices:
		var candidate: Vector2i = enemy_cell + direction
		if not _can_walk(candidate):
			continue
		var occupied := false
		for j in range(enemies.size()):
			if j != index and enemies[j]["active"] and enemies[j]["cell"] == candidate:
				occupied = true
		if occupied:
			continue
		var distance := abs(candidate.x - player_cell.x) + abs(candidate.y - player_cell.y)
		if distance < best_distance:
			best_distance = distance
			best = candidate
	enemies[index]["cell"] = best

func _check_contacts() -> void:
	if game_state != "playing":
		return
	for i in range(enemies.size()):
		if not enemies[i]["active"]:
			continue
		if enemies[i]["cell"] == player_cell:
			if elapsed < hunt_until:
				enemies[i]["active"] = false
				enemy_respawn_at[i] = elapsed + RESPAWN_TIME
				score += 100
				_play_sfx("eat.mp3")
			else:
				# First-pass collision recovery; final damage/respawn rules will be aligned
				# against the original JS implementation during parity testing.
				player_cell = SPAWN_PLAYER
				player_dir = Vector2i.ZERO
				queued_dir = Vector2i.ZERO
				_play_sfx("death.mp3")
				message = "ТЕБЯ ПОЙМАЛИ — ВОЗВРАТ НА СТАРТ"
				return

func _play_music(file: String) -> void:
	if sounds.has(file):
		bg_player.stream = sounds[file]
		bg_player.play()

func _play_sfx(file: String) -> void:
	if sounds.has(file):
		sfx_player.stream = sounds[file]
		sfx_player.play()

func _draw() -> void:
	var viewport := get_viewport_rect().size
	var tile_size := minf(viewport.x / 19.0, viewport.y / 15.0)
	var origin := Vector2((viewport.x - tile_size * 19.0) * 0.5, (viewport.y - tile_size * 15.0) * 0.5)
	draw_rect(Rect2(Vector2.ZERO, viewport), Color("#100914"))
	for y in range(15):
		for x in range(19):
			var rect := Rect2(origin + Vector2(x, y) * tile_size, Vector2.ONE * tile_size)
			var value: int = map_data[y][x]
			draw_rect(rect, Color("#281b2d"))
			if value == 1:
				draw_rect(rect, Color("#4b344d"))
				draw_rect(rect.grow(-tile_size * 0.09), Color("#38253c"))
				draw_line(rect.position + Vector2(2, tile_size * 0.5), rect.position + Vector2(tile_size - 2, tile_size * 0.5), Color("#6a4b67"), 1.0)
			elif value == 0:
				draw_circle(rect.get_center(), tile_size * 0.075, Color("#ffd66b"))
			elif value == 2:
				draw_rect(rect, Color("#302237"))
			if value == 4:
				if textures.has("vodka.png"):
					draw_texture_rect(textures["vodka.png"], rect.grow(-tile_size * 0.12), false)
				else:
					draw_circle(rect.get_center(), tile_size * 0.18, Color("#a45d7e"))
	for i in range(enemies.size()):
		if enemies[i]["active"]:
			_draw_actor(origin, tile_size, enemies[i]["cell"], ["enemy1.png", "enemy2.png", "enemy3.png"][i], Color("#d34d61"))
	_draw_actor(origin, tile_size, player_cell, "hero.png", Color("#f0c4d2"))
	if elapsed < hunt_until:
		draw_arc(origin + (Vector2(player_cell) + Vector2.ONE * 0.5) * tile_size, tile_size * 0.68, 0, TAU, 36, Color("#b37cff"), 2.0)
	var font := ThemeDB.fallback_font
	draw_string(font, Vector2(12, 24), "СПЛЕТНИ", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color.WHITE)
	draw_string(font, Vector2(12, 44), "ОЧКИ: %d   МОНЕТЫ: %d" % [score, coins_left], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("#ffe4a3"))
	if elapsed < hunt_until:
		draw_string(font, Vector2(12, 62), "ВОДКА: %.1f сек" % (hunt_until - elapsed), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("#d7b6ff"))
	if message != "" and game_state != "playing":
		draw_rect(Rect2(Vector2(8, viewport.y * 0.36), Vector2(viewport.x - 16, 110)), Color(0.05, 0.025, 0.07, 0.92))
		draw_string(font, Vector2(20, viewport.y * 0.36 + 32), message, HORIZONTAL_ALIGNMENT_LEFT, viewport.x - 40, 15, Color.WHITE)
		draw_string(font, Vector2(20, viewport.y * 0.36 + 62), "КОСНИСЬ ЭКРАНА, ЧТОБЫ НАЧАТЬ ЗАНОВО", HORIZONTAL_ALIGNMENT_LEFT, viewport.x - 40, 10, Color("#f0c4d2"))

func _draw_actor(origin: Vector2, tile_size: float, cell: Vector2i, file: String, fallback: Color) -> void:
	var rect := Rect2(origin + Vector2(cell) * tile_size + Vector2.ONE * tile_size * 0.08, Vector2.ONE * tile_size * 0.84)
	if textures.has(file):
		draw_texture_rect(textures[file], rect, false)
	else:
		draw_circle(rect.get_center(), tile_size * 0.34, fallback)
