extends Node3D
## Builds the level (textured desert town), then runs the missions.

const Player = preload("res://player.gd")
const Enemy = preload("res://enemy.gd")
const Pickup = preload("res://pickup.gd")
const Hud = preload("res://hud.gd")

var player
var hud
var rng := RandomNumberGenerator.new()
var _mats := {}
var _advancing := false
var _bush_mesh: SphereMesh
var _barrel_mesh: CylinderMesh

func _ready() -> void:
	rng.seed = 2031
	Game.map_rects.clear()
	_build_environment()
	_build_terrain()
	_build_town()
	_build_props()
	player = Player.new()
	player.position = Vector3(0, 1.2, 60)
	add_child(player)
	hud = Hud.new()
	hud.player = player
	hud.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(hud)
	player.died.connect(_on_player_died)
	_spawn_for_mission(0)
	Game.start_mission(0)

# ---------- look ----------
func _build_environment() -> void:
	var env := Environment.new()
	var sky := Sky.new()
	var mat := ProceduralSkyMaterial.new()
	mat.sky_top_color = Color(0.24, 0.47, 0.82)
	mat.sky_horizon_color = Color(0.86, 0.82, 0.74)
	mat.sky_curve = 0.12
	mat.ground_bottom_color = Color(0.45, 0.38, 0.28)
	mat.ground_horizon_color = Color(0.86, 0.8, 0.7)
	mat.sun_angle_max = 20.0
	mat.sun_curve = 0.08
	sky.sky_material = mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.65
	env.ambient_light_sky_contribution = 0.85
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.0
	env.tonemap_white = 6.0
	env.fog_enabled = true
	env.fog_light_color = Color(0.85, 0.8, 0.7)
	env.fog_density = 0.0045
	env.fog_sun_scatter = 0.25
	env.fog_aerial_perspective = 0.4
	env.fog_sky_affect = 0.35
	env.glow_enabled = true
	env.glow_intensity = 0.45
	env.glow_bloom = 0.05
	env.glow_hdr_threshold = 1.1
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.08
	env.adjustment_contrast = 1.06
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38, 35, 0)
	sun.light_color = Color(1.0, 0.92, 0.8)
	sun.light_energy = 1.7
	sun.shadow_enabled = true
	sun.shadow_bias = 0.04
	sun.shadow_blur = 1.2
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 55.0
	sun.directional_shadow_fade_start = 0.8
	add_child(sun)

func _noise_tex(c1: Color, c2: Color, freq: float, normal := false) -> NoiseTexture2D:
	var n := FastNoiseLite.new()
	n.seed = rng.randi()
	n.frequency = freq
	n.fractal_octaves = 4
	var t := NoiseTexture2D.new()
	t.width = 256
	t.height = 256
	t.seamless = true
	t.noise = n
	if normal:
		t.as_normal_map = true
		t.bump_strength = 6.0
	else:
		var g := Gradient.new()
		g.set_color(0, c1)
		g.set_color(1, c2)
		t.color_ramp = g
	return t

func _tex_mat(key: String, c1: Color, c2: Color, freq: float, scale: float, rough := 0.9) -> StandardMaterial3D:
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_texture = _noise_tex(c1, c2, freq)
	m.normal_enabled = true
	m.normal_texture = _noise_tex(c1, c2, freq * 2.0, true)
	m.roughness = rough
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE * scale
	_mats[key] = m
	return m

func _col(c: Color, rough := 0.9) -> StandardMaterial3D:
	var key := "c_" + c.to_html() + str(rough)
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	_mats[key] = m
	return m

func _glass() -> StandardMaterial3D:
	if _mats.has("glass"):
		return _mats["glass"]
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.12, 0.2, 0.3)
	m.metallic = 0.8
	m.roughness = 0.1
	m.emission_enabled = true
	m.emission = Color(0.1, 0.2, 0.3)
	m.emission_energy_multiplier = 0.4
	_mats["glass"] = m
	return m

func _box(size: Vector3, pos: Vector3, mat: Material, rot_y := 0.0, collide := true, shadow := true, vis := 0.0) -> Node3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	if not shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if vis > 0.0:
		mi.visibility_range_end = vis
		mi.visibility_range_end_margin = 5.0
		mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	var root: Node3D = mi
	if collide:
		var body := StaticBody3D.new()
		body.add_child(mi)
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = size
		cs.shape = sh
		body.add_child(cs)
		root = body
	root.position = pos
	root.rotation.y = rot_y
	add_child(root)
	return root

func _in_building(p: Vector3) -> bool:
	for r in Game.map_rects:
		var c: Vector3 = r[0]
		var s: Vector2 = r[1]
		if absf(p.x - c.x) < s.x / 2 + 2.0 and absf(p.z - c.z) < s.y / 2 + 2.0:
			return true
	return false

# ---------- world ----------
func _build_terrain() -> void:
	var sand := _tex_mat("sand", Color(0.8, 0.68, 0.47), Color(0.62, 0.5, 0.33), 0.08, 0.12)
	_box(Vector3(260, 1, 260), Vector3(0, -0.5, 0), sand, 0.0, true, false)
	_build_hills()
	var wall := _tex_mat("wall", Color(0.7, 0.62, 0.5), Color(0.5, 0.44, 0.36), 0.2, 0.3)
	for s in [-1, 1]:
		_box(Vector3(240, 5, 2), Vector3(0, 2.5, 110 * s), wall)
		_box(Vector3(2, 5, 240), Vector3(110 * s, 2.5, 0), wall)
	var road := _tex_mat("road", Color(0.22, 0.22, 0.24), Color(0.32, 0.31, 0.3), 0.3, 0.2, 0.8)
	_box(Vector3(9, 0.06, 200), Vector3(0, 0.0, -10), road, 0.0, false, false)
	_box(Vector3(180, 0.06, 9), Vector3(0, 0.005, 4), road, 0.0, false, false)
	var paint := _col(Color(0.95, 0.85, 0.2))
	for z in range(-100, 90, 8):
		if absf(z - 4.0) < 6.0:
			continue
		_box(Vector3(0.3, 0.08, 3), Vector3(0, 0.0, z), paint, 0.0, false, false, 80.0)
	var rock := _tex_mat("rock", Color(0.58, 0.52, 0.46), Color(0.35, 0.32, 0.3), 0.3, 0.5)
	for i in 35:
		var p := Vector3(rng.randf_range(-100, 100), 0, rng.randf_range(-100, 100))
		if absf(p.x) < 55 and p.z > -90 and p.z < 45:
			continue
		var sz := rng.randf_range(1.5, 4.5)
		_box(Vector3(sz, sz * 0.7, sz * 1.2), p + Vector3(0, sz * 0.3, 0), rock, rng.randf() * TAU)

func _build_town() -> void:
	var palette := [Color(0.88, 0.74, 0.52), Color(0.8, 0.46, 0.32), Color(0.55, 0.72, 0.82), Color(0.76, 0.8, 0.6), Color(0.92, 0.87, 0.76)]
	var spots := [Vector3(-22, 0, -12), Vector3(20, 0, -22), Vector3(-8, 0, -42), Vector3(26, 0, 16), Vector3(-30, 0, 20), Vector3(-40, 0, -40), Vector3(42, 0, -45)]
	var i := 0
	for b in spots:
		_building(b, Vector3(12, 5 + (i % 2) * 3, 10), palette[i % palette.size()], "bld%d" % (i % palette.size()))
		i += 1
	_building(Vector3(0, 0, -78), Vector3(18, 4, 14), Color(0.42, 0.45, 0.38), "bunker")

func _building(c: Vector3, size: Vector3, color: Color, key: String) -> void:
	var mat := _tex_mat(key, color, color.darkened(0.22), 0.25, 0.35)
	var t := 0.4
	var h := size.y
	_box(Vector3(size.x, h, t), c + Vector3(0, h / 2, -size.z / 2), mat)
	_box(Vector3(t, h, size.z), c + Vector3(-size.x / 2, h / 2, 0), mat)
	_box(Vector3(t, h, size.z), c + Vector3(size.x / 2, h / 2, 0), mat)
	var side := (size.x - 2.4) / 2
	_box(Vector3(side, h, t), c + Vector3(-(side / 2 + 1.2), h / 2, size.z / 2), mat)
	_box(Vector3(side, h, t), c + Vector3(side / 2 + 1.2, h / 2, size.z / 2), mat)
	_box(Vector3(2.4, h - 2.6, t), c + Vector3(0, 2.6 + (h - 2.6) / 2, size.z / 2), mat)
	var roof := _tex_mat("roof", Color(0.45, 0.42, 0.4), Color(0.3, 0.28, 0.27), 0.3, 0.4)
	_box(Vector3(size.x + 0.6, 0.35, size.z + 0.6), c + Vector3(0, h + 0.15, 0), roof)
	var glass := _glass()
	for wx in [-size.x / 2 + 2.0, size.x / 2 - 2.0]:
		for fy in range(int(h / 3.0)):
			var y := 1.8 + fy * 3.0
			_box(Vector3(1.4, 1.1, 0.08), c + Vector3(wx, y, size.z / 2 + 0.22), glass, 0.0, false, false, 90.0)
			_box(Vector3(1.4, 1.1, 0.08), c + Vector3(wx, y, -size.z / 2 - 0.22), glass, 0.0, false, false, 90.0)
	var trim := _col(color.darkened(0.45))
	_box(Vector3(2.8, 0.25, 0.5), c + Vector3(0, 2.6, size.z / 2), trim, 0.0, false, false, 90.0)
	Game.map_rects.append([c, Vector2(size.x, size.z)])

func _build_props() -> void:
	var crate := _tex_mat("crate", Color(0.62, 0.43, 0.22), Color(0.42, 0.28, 0.14), 0.6, 0.9)
	for i in 30:
		var p := Vector3(rng.randf_range(-60, 60), 0.6, rng.randf_range(-85, 40))
		if absf(p.x) < 5.5 or _in_building(p):
			continue
		_box(Vector3(1.2, 1.2, 1.2), p, crate, rng.randf() * TAU, true, true, 110.0)
	var cont_cols := [Color(0.82, 0.22, 0.15), Color(0.15, 0.42, 0.78), Color(0.25, 0.58, 0.3), Color(0.92, 0.62, 0.1)]
	for i in 10:
		var p := Vector3(rng.randf_range(-70, 70), 1.3, rng.randf_range(-75, 40))
		if absf(p.x) < 9.0 or _in_building(p):
			continue
		var col: Color = cont_cols[i % 4]
		_box(Vector3(6, 2.6, 2.4), p, _tex_mat("cont%d" % (i % 4), col, col.darkened(0.3), 1.5, 0.6, 0.6), rng.randf() * TAU)
	var bag := _tex_mat("bag", Color(0.66, 0.6, 0.42), Color(0.5, 0.45, 0.3), 0.8, 1.0)
	for i in 16:
		var p := Vector3(rng.randf_range(-50, 50), 0.5, rng.randf_range(-75, 40))
		if absf(p.x) < 5.5 or _in_building(p):
			continue
		_box(Vector3(3.0, 1.0, 0.8), p, bag, rng.randf() * TAU, true, true, 110.0)
	var barrel_cols := [Color(0.85, 0.15, 0.1), Color(0.1, 0.35, 0.8), Color(0.95, 0.75, 0.1)]
	for i in 24:
		var p := Vector3(rng.randf_range(-60, 60), 0.6, rng.randf_range(-85, 40))
		if absf(p.x) < 5.5 or _in_building(p):
			continue
		_barrel(p, barrel_cols[i % 3])
	for i in 45:
		var p := Vector3(rng.randf_range(-100, 100), 0, rng.randf_range(-100, 100))
		if absf(p.x) < 6.0 or _in_building(p):
			continue
		_palm(p)
	for i in 70:
		var p := Vector3(rng.randf_range(-100, 100), 0, rng.randf_range(-100, 100))
		if absf(p.x) < 5.0 or _in_building(p):
			continue
		_bush(p)
	var wood := _tex_mat("wood", Color(0.45, 0.32, 0.2), Color(0.3, 0.2, 0.12), 0.5, 0.8)
	for t in [Vector3(-48, 0, -62), Vector3(48, 0, -62)]:
		for o in [Vector3(-1.5, 4, -1.5), Vector3(1.5, 4, 1.5), Vector3(-1.5, 4, 1.5), Vector3(1.5, 4, -1.5)]:
			_box(Vector3(0.4, 8, 0.4), t + o, wood)
		_box(Vector3(4, 0.4, 4), t + Vector3(0, 8, 0), wood)
		_box(Vector3(4.4, 1.0, 0.2), t + Vector3(0, 8.7, 2.1), wood)

func _barrel(p: Vector3, col: Color) -> void:
	var body := StaticBody3D.new()
	var mi := MeshInstance3D.new()
	if _barrel_mesh == null:
		_barrel_mesh = CylinderMesh.new()
		_barrel_mesh.top_radius = 0.4
		_barrel_mesh.bottom_radius = 0.4
		_barrel_mesh.height = 1.2
		_barrel_mesh.radial_segments = 14
		_barrel_mesh.rings = 1
	mi.mesh = _barrel_mesh
	mi.visibility_range_end = 100.0
	mi.material_override = _col(col, 0.5)
	body.add_child(mi)
	var cs := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = 0.4
	sh.height = 1.2
	cs.shape = sh
	body.add_child(cs)
	body.position = p
	add_child(body)

func _palm(p: Vector3) -> void:
	var h := rng.randf_range(4.5, 7.5)
	var body := StaticBody3D.new()
	body.position = p
	add_child(body)
	var trunk := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.14
	cm.bottom_radius = 0.26
	cm.height = h
	cm.radial_segments = 8
	cm.rings = 2
	trunk.mesh = cm
	trunk.material_override = _tex_mat("trunk", Color(0.52, 0.37, 0.22), Color(0.36, 0.25, 0.15), 1.5, 1.0)
	trunk.position.y = h / 2
	body.add_child(trunk)
	var cs := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = 0.25
	sh.height = h
	cs.shape = sh
	cs.position.y = h / 2
	body.add_child(cs)
	var leaf_mat := _col(Color(0.2, 0.62, 0.22), 0.8)
	var leaf_mesh := BoxMesh.new()
	leaf_mesh.size = Vector3(0.7, 0.06, 2.8)
	for k in 7:
		var pivot := Node3D.new()
		pivot.position.y = h
		pivot.rotation = Vector3(0, k * TAU / 7.0 + rng.randf() * 0.3, 0)
		body.add_child(pivot)
		var leaf := MeshInstance3D.new()
		leaf.mesh = leaf_mesh
		leaf.material_override = leaf_mat
		leaf.position = Vector3(0, -0.35, -1.3)
		leaf.rotation.x = -0.45
		leaf.visibility_range_end = 120.0
		pivot.add_child(leaf)

func _bush(p: Vector3) -> void:
	var cols := [Color(0.25, 0.56, 0.2), Color(0.36, 0.62, 0.18), Color(0.2, 0.46, 0.25)]
	var mi := MeshInstance3D.new()
	if _bush_mesh == null:
		_bush_mesh = SphereMesh.new()
		_bush_mesh.radius = 1.0
		_bush_mesh.height = 1.4
		_bush_mesh.radial_segments = 10
		_bush_mesh.rings = 5
	var r := rng.randf_range(0.5, 1.1)
	mi.mesh = _bush_mesh
	mi.scale = Vector3.ONE * r
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 70.0
	mi.visibility_range_end_margin = 6.0
	mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	mi.material_override = _col(cols[rng.randi() % 3], 0.9)
	mi.position = p + Vector3(0, r * 0.4, 0)
	add_child(mi)

# ---------- missions ----------
func _spawn_enemy(pos: Vector3, boss := false, objective := true) -> void:
	var e = Enemy.new()
	e.position = pos
	e.target = player
	e.is_boss = boss
	add_child(e)
	if objective:
		e.add_to_group("objective")
	e.killed.connect(_on_enemy_killed)

func _spawn_for_mission(i: int) -> void:
	match i:
		0:
			var placed := 0
			while placed < 6:
				var sp := Vector3(rng.randf_range(-24, 24), 1.0, rng.randf_range(12, 38))
				if _in_building(sp):
					continue
				_spawn_enemy(sp)
				placed += 1
		1:
			for p in [Vector3(-22, 0.5, -14), Vector3(20, 0.5, -24), Vector3(-8, 0.5, -44)]:
				var pk = Pickup.new()
				pk.position = p
				add_child(pk)
				pk.add_to_group("objective")
				pk.collected.connect(_on_pickup)
			for k in 5:
				_spawn_enemy(Vector3(rng.randf_range(-35, 35), 1.0, rng.randf_range(-50, -5)), false, false)
		2:
			_spawn_enemy(Vector3(0, 1.0, -70), true)
			for k in 6:
				_spawn_enemy(Vector3(rng.randf_range(-15, 15), 1.0, rng.randf_range(-64, -52)), false, false)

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
	if _advancing:
		return
	_advancing = true
	for n in get_tree().get_nodes_in_group("objective"):
		n.remove_from_group("objective")
	var nxt := Game.current + 1
	if nxt >= Game.missions.size():
		hud.show_message("המבצע הושלם! חזרת הביתה בשלום.")
		return
	hud.show_message("המשימה הושלמה!")
	player.heal_full()
	await get_tree().create_timer(2.5).timeout
	hud.show_message("")
	_spawn_for_mission(nxt)
	Game.start_mission(nxt)
	_advancing = false

func _on_player_died() -> void:
	hud.show_message("נפלת בקרב. מתחיל מחדש...")
	await get_tree().create_timer(3.0).timeout
	get_tree().reload_current_scene()

func _build_hills() -> void:
	# distant dunes / mountains outside the walls (no collision, no shadow)
	var m := _tex_mat("hill", Color(0.74, 0.6, 0.42), Color(0.55, 0.43, 0.3), 0.05, 0.03)
	var hm := CylinderMesh.new()
	hm.top_radius = 0.0
	hm.bottom_radius = 1.0
	hm.height = 1.0
	hm.radial_segments = 9
	hm.rings = 1
	for i in 22:
		var a := TAU * i / 22.0 + rng.randf() * 0.2
		var d := rng.randf_range(150, 230)
		var mi := MeshInstance3D.new()
		mi.mesh = hm
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var w := rng.randf_range(35, 70)
		var h := rng.randf_range(14, 40)
		mi.scale = Vector3(w, h, w * rng.randf_range(0.7, 1.3))
		mi.position = Vector3(cos(a) * d, h / 2 - 1.0, sin(a) * d)
		mi.rotation.y = rng.randf() * TAU
		add_child(mi)
	var floor_m := _tex_mat("sand_far", Color(0.78, 0.66, 0.46), Color(0.64, 0.52, 0.36), 0.03, 0.03)
	var fl := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(700, 700)
	fl.mesh = pm
	fl.material_override = floor_m
	fl.position.y = -0.02
	fl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(fl)
