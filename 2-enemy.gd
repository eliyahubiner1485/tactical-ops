extends CharacterBody3D
## Enemy soldier with simple AI: patrol, spot, chase, take cover distance, shoot.

signal killed(enemy)

var target: Node3D
var is_boss := false
var health := 100.0
var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var state := "patrol"
var _patrol_to := Vector3.ZERO
var _shoot_timer := 1.5
var _think := 0.0
var _dead := false
var _flash: OmniLight3D
var _body_mat: StandardMaterial3D
var _vest_color := Color.BLACK
var _marker: Label3D
var _hp: Label3D
var _max_health := 100.0
var _legs: Array = []
var _arms: Array = []
var _walk := 0.0
var _audio: AudioStreamPlayer3D
var _muzzle_fx: MeshInstance3D
static var _mat_cache := {}

func _ready() -> void:
	add_to_group("enemies")
	if is_boss:
		health = 600.0
		scale = Vector3.ONE * 1.25
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.4
	cap.height = 1.8
	cs.shape = cap
	add_child(cs)
	_build_body()
	_patrol_to = global_position + Vector3(randf_range(-10, 10), 0, randf_range(-10, 10))
	_shoot_timer = randf_range(1.0, 2.5)

func _mesh(mesh: Mesh, pos: Vector3, color: Color, unique := false, emit := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var key := color.to_html() + str(emit)
	var m: StandardMaterial3D
	if not unique and _mat_cache.has(key):
		m = _mat_cache[key]
	else:
		m = StandardMaterial3D.new()
		m.albedo_color = color
		m.roughness = 0.85
		if emit > 0.0:
			m.emission_enabled = true
			m.emission = color
			m.emission_energy_multiplier = emit
		if not unique:
			_mat_cache[key] = m
	if mesh is BoxMesh and (mesh as BoxMesh).size.y < 0.3:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.mesh = mesh
	mi.material_override = m
	mi.position = pos
	add_child(mi)
	return mi

func _limb(size: Vector3, pivot: Vector3, color: Color) -> Node3D:
	var p := Node3D.new()
	p.position = pivot
	add_child(p)
	var mi := _mesh(_box_m(size.x, size.y, size.z), Vector3(0, -size.y / 2, 0), color)
	mi.reparent(p, false)
	return p

func _part(mesh: Mesh, pos: Vector3, color: Color, emit := 0.0, unique := false) -> MeshInstance3D:
	return _mesh(mesh, pos, color, unique, emit)

func _box_m(x: float, y: float, z: float) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = Vector3(x, y, z)
	return b

func _build_body() -> void:
	# Desert-camo uniforms with red armbands/markers so enemies still stand out.
	var uniform := Color(0.14, 0.14, 0.15) if is_boss else Color(0.36, 0.33, 0.24)
	var vest := Color(0.08, 0.08, 0.08) if is_boss else Color(0.22, 0.24, 0.17)
	var accent := Color(1.0, 0.55, 0.0) if is_boss else Color(0.9, 0.12, 0.08)
	var skin := Color(0.66, 0.5, 0.38)
	var boots := Color(0.12, 0.1, 0.08)
	_vest_color = vest
	var t := _part(_box_m(0.5, 0.6, 0.3), Vector3(0, 0.18, 0), vest, 0.0, true)
	_body_mat = t.material_override
	_part(_box_m(0.44, 0.22, 0.08), Vector3(0, 0.12, -0.18), vest.darkened(0.25))     # pouches
	_part(_box_m(0.42, 0.18, 0.12), Vector3(0, 0.25, 0.2), uniform.darkened(0.3))    # backpack
	_part(_box_m(0.46, 0.14, 0.28), Vector3(0, -0.17, 0), uniform)                     # hips
	for sx in [-0.12, 0.12]:
		var leg := _limb(Vector3(0.18, 0.78, 0.2), Vector3(sx, -0.2, 0), uniform)
		var boot := _mesh(_box_m(0.2, 0.13, 0.3), Vector3(0, -0.74, -0.04), boots)
		boot.reparent(leg, false)
		_legs.append(leg)
	for sx in [-0.33, 0.33]:
		var arm := _limb(Vector3(0.14, 0.55, 0.14), Vector3(sx, 0.45, -0.02), uniform)
		var band := _part(_box_m(0.15, 0.07, 0.15), Vector3(0, -0.12, 0), accent, 0.8)
		band.reparent(arm, false)
		arm.rotation.x = 0.9
		_arms.append(arm)
	var neck := _box_m(0.12, 0.1, 0.12)
	_part(neck, Vector3(0, 0.52, 0), skin)
	var head := SphereMesh.new(); head.radius = 0.15; head.height = 0.3; head.radial_segments = 12; head.rings = 6
	_part(head, Vector3(0, 0.68, 0), skin)
	var helmet := SphereMesh.new(); helmet.radius = 0.18; helmet.height = 0.22; helmet.radial_segments = 12; helmet.rings = 6
	_part(helmet, Vector3(0, 0.77, 0), accent if is_boss else uniform.darkened(0.15))
	_part(_box_m(0.28, 0.05, 0.04), Vector3(0, 0.7, -0.14), Color(0.03, 0.03, 0.03))   # goggles
	_part(_box_m(0.06, 0.1, 0.8), Vector3(0.18, 0.26, -0.48), Color(0.07, 0.07, 0.07)) # rifle
	_part(_box_m(0.04, 0.12, 0.06), Vector3(0.18, 0.15, -0.42), Color(0.07, 0.07, 0.07))
	_muzzle_fx = MeshInstance3D.new()
	var fq := QuadMesh.new()
	fq.size = Vector2(0.3, 0.3)
	var fm := StandardMaterial3D.new()
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	fm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	fm.albedo_color = Color(3.0, 2.0, 0.8)
	fq.material = fm
	_muzzle_fx.mesh = fq
	_muzzle_fx.position = Vector3(0.18, 0.27, -0.92)
	_muzzle_fx.visible = false
	_muzzle_fx.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_muzzle_fx)
	_audio = AudioStreamPlayer3D.new()
	_audio.stream = Game.gunshot()
	_audio.unit_size = 9.0
	_audio.max_distance = 140.0
	_audio.volume_db = -3.0
	_audio.pitch_scale = 0.85
	_audio.max_polyphony = 2
	add_child(_audio)
	_flash = OmniLight3D.new()
	_flash.position = Vector3(0.22, 0.25, -1.0)
	_flash.light_color = Color(1, 0.7, 0.3)
	_flash.omni_range = 5
	_flash.light_energy = 0
	add_child(_flash)
	# Floating marker (seen through walls) and health bar.
	var f := SystemFont.new()
	f.font_names = PackedStringArray(["Noto Sans Hebrew", "Roboto", "sans-serif"])
	_marker = Label3D.new()
	_marker.font = f
	_marker.text = "מפקד" if is_boss else "▼"
	_marker.font_size = 64
	_marker.outline_size = 12
	_marker.modulate = accent
	_marker.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_marker.no_depth_test = true
	_marker.fixed_size = true
	_marker.pixel_size = 0.0006
	_marker.position = Vector3(0, 1.35, 0)
	add_child(_marker)
	_hp = Label3D.new()
	_hp.font = f
	_hp.font_size = 48
	_hp.outline_size = 10
	_hp.modulate = Color(0.3, 1, 0.3)
	_hp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_hp.pixel_size = 0.004
	_hp.position = Vector3(0, 1.08, 0)
	add_child(_hp)
	_max_health = health
	_update_hp()

func _update_hp() -> void:
	if _hp == null:
		return
	var n := int(ceil(clampf(health / _max_health, 0.0, 1.0) * 10.0))
	_hp.text = "|".repeat(n)
	_hp.modulate = Color(0.3, 1, 0.3) if n > 5 else (Color(1, 0.8, 0.2) if n > 2 else Color(1, 0.2, 0.2))

func _can_see() -> bool:
	if not is_instance_valid(target):
		return false
	var from := global_position + Vector3(0, 0.6, 0)
	var to := target.global_position + Vector3(0, 0.6, 0)
	if from.distance_to(to) > 45.0:
		return false
	var q := PhysicsRayQueryParameters3D.create(from, to)
	q.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return hit and hit.collider == target

func _physics_process(delta: float) -> void:
	if _dead:
		return
	if not is_on_floor():
		velocity.y -= gravity * delta
	_flash.light_energy = move_toward(_flash.light_energy, 0, delta * 40)
	_think -= delta
	var sees := false
	if _think <= 0:
		_think = 0.25
		sees = _can_see()
		if sees:
			state = "attack"
		elif state == "attack":
			state = "chase"
	var dir := Vector3.ZERO
	var speed := 2.0
	match state:
		"patrol":
			dir = _patrol_to - global_position
			if Vector2(dir.x, dir.z).length() < 1.0:
				_patrol_to = global_position + Vector3(randf_range(-12, 12), 0, randf_range(-12, 12))
		"chase":
			if is_instance_valid(target):
				dir = target.global_position - global_position
				speed = 4.0
		"attack":
			if is_instance_valid(target):
				var to_t := target.global_position - global_position
				var d := Vector2(to_t.x, to_t.z).length()
				if d > 18.0:
					dir = to_t
					speed = 3.5
				elif d < 8.0:
					dir = -to_t
					speed = 2.5
				_shoot_timer -= delta
				if _shoot_timer <= 0 and _can_see():
					_fire(d)
	dir.y = 0
	if dir.length() > 0.1:
		dir = dir.normalized()
		velocity.x = dir.x * speed
		velocity.z = dir.z * speed
	else:
		velocity.x = 0
		velocity.z = 0
	var face := target.global_position if (state != "patrol" and is_instance_valid(target)) else global_position + dir
	face.y = global_position.y
	if face.distance_to(global_position) > 0.1:
		look_at(face, Vector3.UP)
	move_and_slide()
	_animate(delta)

func _animate(delta: float) -> void:
	var spd := Vector2(velocity.x, velocity.z).length()
	if spd > 0.3:
		_walk += delta * spd * 2.4
	else:
		_walk = move_toward(_walk, roundf(_walk / PI) * PI, delta * 4.0)
	var sw := sin(_walk) * clampf(spd / 3.0, 0.0, 1.0) * 0.6
	if _legs.size() == 2:
		_legs[0].rotation.x = sw
		_legs[1].rotation.x = -sw
	var aim := 1.35 if state == "attack" else 0.9
	for a in _arms:
		a.rotation.x = lerpf(a.rotation.x, aim, clampf(delta * 6.0, 0.0, 1.0))
	if _muzzle_fx.visible and _flash.light_energy < 1.0:
		_muzzle_fx.visible = false

func _fire(dist: float) -> void:
	_shoot_timer = randf_range(0.5, 0.9) if is_boss else randf_range(0.9, 1.7)
	_flash.light_energy = 3.0
	_muzzle_fx.visible = true
	_audio.play()
	var chance: float = clamp(0.75 - dist / 60.0, 0.15, 0.75)
	if randf() < chance and target.has_method("take_damage"):
		target.take_damage(14.0 if is_boss else 7.0)

func take_damage(amount: float) -> void:
	if _dead:
		return
	health -= amount
	_update_hp()
	state = "attack" if _can_see() else "chase"
	_body_mat.albedo_color = Color(1, 1, 1)
	get_tree().create_timer(0.08).timeout.connect(_restore_color)
	if health <= 0:
		_die()

func _restore_color() -> void:
	if _body_mat:
		_body_mat.albedo_color = _vest_color

func _die() -> void:
	_dead = true
	remove_from_group("objective")
	remove_from_group("enemies")
	if _marker:
		_marker.visible = false
	if _hp:
		_hp.visible = false
	killed.emit(self)
	collision_layer = 0
	var tw := create_tween()
	tw.tween_property(self, "rotation:x", -PI / 2, 0.4)
	tw.tween_property(self, "position:y", position.y - 0.6, 0.3)
	tw.tween_interval(4.0)
	tw.tween_callback(queue_free)
