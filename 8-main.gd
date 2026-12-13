extends Node3D
## Builds the level: lighting, terrain, buildings, cover, then runs missions.

const Player = preload("res://player.gd")
const Enemy = preload("res://enemy.gd")
const Pickup = preload("res://pickup.gd")
const Hud = preload("res://hud.gd")

var player: CharacterBody3D
var hud: CanvasLayer
var rng := RandomNumberGenerator.new()

func _ready() -> void:
	rng.seed = 2031
	_build_environment()
	_build_terrain()
	_build_base()
	player = Player.new()
	player.position = Vector3(0, 1.2, 40)
	add_child(player)
	hud = Hud.new()
	hud.player = player
	add_child(hud)
	player.died.connect(_on_player_died)
	Game.start_mission(0)
	_spawn_for_mission(0)

func _build_environment() -> void:
	var env := Environment.new()
	var sky := Sky.new()
	var mat := ProceduralSkyMaterial.new()
	mat.sky_top_color = Color(0.35, 0.5, 0.72)
	mat.sky_horizon_color = Color(0.85, 0.78, 0.65)
	mat.ground_horizon_color = Color(0.7, 0.62, 0.5)
	mat.sun_angle_max = 20.0
	sky.sky_material = mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_light_color = Color(0.8, 0.74, 0.62)
	env.fog_density = 0.006
	env.glow_enabled = true
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38, 35, 0)
	sun.light_color = Color(1.0, 0.93, 0.8)
	sun.light_energy = 1.3
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 80.0
	add_child(sun)

func _mat(c: Color, rough := 0.9) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	return m

func _box(size: Vector3, pos: Vector3, color: Color, rot_y := 0.0) -> StaticBody3D:
	var body := StaticBody3D.new()
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	bm.material = _mat(color)
	mi.mesh = bm
	body.add_child(mi)
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	body.add_child(cs)
	body.position = pos
	body.rotation.y = rot_y
	add_child(body)
	return body

func _build_terrain() -> void:
	_box(Vector3(200, 1, 200), Vector3(0, -0.5, 0), Color(0.62, 0.53, 0.38))
	# Perimeter walls
	for s in [-1, 1]:
		_box(Vector3(200, 6, 2), Vector3(0, 3, 100 * s), Color(0.5, 0.45, 0.38))
		_box(Vector3(2, 6, 200), Vector3(100 * s, 3, 0), Color(0.5, 0.45, 0.38))
	# Rocks / dunes
	for i in 40:
		var p := Vector3(rng.randf_range(-90, 90), 0, rng.randf_range(-90, 90))
		if p.length() < 12:
			continue
		var s := rng.randf_range(1.5, 4.5)
		_box(Vector3(s, s * 0.7, s * 1.2), p + Vector3(0, s * 0.3, 0), Color(0.55, 0.47, 0.36), rng.randf() * TAU)

func _build_base() -> void:
	var concrete := Color(0.66, 0.64, 0.6)
	# Buildings with doorways
	var spots := [Vector3(-20, 0, -10), Vector3(18, 0, -18), Vector3(-5, 0, -40), Vector3(25, 0, 15), Vector3(-30, 0, 20)]
	for b in spots:
		_building(b, Vector3(12, 5, 10), concrete)
	# Bunker for the boss
	_building(Vector3(0, 0, -70), Vector3(18, 4, 14), Color(0.4, 0.42, 0.38))
	# Cover: crates, sandbags, containers
	for i in 30:
		var p := Vector3(rng.randf_range(-60, 60), 0.6, rng.randf_range(-75, 35))
		_box(Vector3(1.2, 1.2, 1.2), p, Color(0.45, 0.33, 0.2), rng.randf() * TAU)
	for i in 8:
		var p := Vector3(rng.randf_range(-60, 60), 1.3, rng.randf_range(-60, 30))
		var col: Color = [Color(0.55, 0.2, 0.15), Color(0.2, 0.35, 0.5), Color(0.3, 0.42, 0.25)][i % 3]
		_box(Vector3(6, 2.6, 2.4), p, col, rng.randf() * TAU)
	# Watchtowers
	for t in [Vector3(-45, 0, -45), Vector3(45, 0, -45)]:
		_box(Vector3(0.4, 8, 0.4), t + Vector3(-1.5, 4, -1.5), Color(0.35, 0.28, 0.2))
		_box(Vector3(0.4, 8, 0.4), t + Vector3(1.5, 4, 1.5), Color(0.35, 0.28, 0.2))
		_box(Vector3(4, 0.4, 4), t + Vector3(0, 8, 0), Color(0.35, 0.28, 0.2))

func _building(c: Vector3, size: Vector3, color: Color) -> void:
	var t := 0.4
	var h := size.y
	_box(Vector3(size.x, h, t), c + Vector3(0, h / 2, -size.z / 2), color)
	_box(Vector3(t, h, size.z), c + Vector3(-size.x / 2, h / 2, 0), color)
	_box(Vector3(t, h, size.z), c + Vector3(size.x / 2, h / 2, 0), color)
	var side := (size.x - 2.4) / 2
	_box(Vector3(side, h, t), c + Vector3(-(side / 2 + 1.2), h / 2, size.z / 2), color)
	_box(Vector3(side, h, t), c + Vector3(side / 2 + 1.2, h / 2, size.z / 2), color)
	_box(Vector3(size.x, t, size.z), c + Vector3(0, h, 0), color.darkened(0.2))

func _spawn_enemy(pos: Vector3, boss := false) -> void:
	var e := Enemy.new()
	e.position = pos
	e.target = player
	e.is_boss = boss
	add_child(e)
	e.killed.connect(_on_enemy_killed)

func _spawn_for_mission(i: int) -> void:
	match i:
		0:
			for k in 6:
				_spawn_enemy(Vector3(rng.randf_range(-40, 40), 1.0, rng.randf_range(-30, 10)))
		1:
			for p in [Vector3(-20, 0.5, -12), Vector3(18, 0.5, -20), Vector3(-5, 0.5, -42)]:
				var pk := Pickup.new()
				pk.position = p
				add_child(pk)
				pk.collected.connect(_on_pickup)
			for k in 5:
				_spawn_enemy(Vector3(rng.randf_range(-35, 35), 1.0, rng.randf_range(-45, 0)))
		2:
			_spawn_enemy(Vector3(0, 1.0, -66), true)
			for k in 6:
				_spawn_enemy(Vector3(rng.randf_range(-15, 15), 1.0, rng.randf_range(-75, -55)))

func _on_enemy_killed(e) -> void:
	var done := false
	if e.is_boss:
		done = Game.add_progress("boss")
	else:
		done = Game.add_progress("kill")
	if done:
		_next_mission()

func _on_pickup() -> void:
	if Game.add_progress("collect"):
		_next_mission()

func _next_mission() -> void:
	var n := Game.current + 1
	if n >= Game.missions.size():
		hud.show_message("המבצע הושלם! חזרת הביתה בשלום.")
		return
	player.heal_full()
	await get_tree().create_timer(2.0).timeout
	Game.start_mission(n)
	_spawn_for_mission(n)

func _on_player_died() -> void:
	hud.show_message("נפלת בקרב. מתחיל מחדש...")
	await get_tree().create_timer(3.0).timeout
	get_tree().reload_current_scene()
