extends CharacterBody3D
## First-person soldier: movement, look, rifle (hitscan), aim-down-sights
## (red dot / 4x scope), recoil, sway, tracers, impacts, sound, health, ammo.

signal died
signal stats_changed
signal hit_confirmed(head)

const SPEED := 5.5
const SPRINT := 8.5
const AIM_SPEED := 3.2
const JUMP := 4.5
const MAG := 30
const HIP_FOV := 75.0
const AIM_FOVS := [75.0, 48.0, 17.0]
const AIM_SENS := [1.0, 0.55, 0.22]
const HIP_POS := Vector3(0.22, -0.2, -0.42)
const ADS_POS := Vector3(0.0, -0.093, -0.27)

var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var health := 100.0
var ammo := MAG
var reserve := 180
var reloading := false
var dead := false
var aim_level := 0          # 0 hip, 1 red dot, 2 scope x4
var moving := false

# Set by the HUD (touch) or keyboard/mouse
var move_input := Vector2.ZERO
var firing := false
var look_sensitivity := 0.18

var head: Node3D
var camera: Camera3D
var gun: Node3D
var flash: OmniLight3D
var _muzzle: Node3D
var _flash_mesh: Node3D
var _audio: AudioStreamPlayer
var _cooldown := 0.0
var _recoil := 0.0
var _kick := 0.0
var _bob := 0.0
var _t := 0.0
var _aim_blend := 0.0
var _sway := Vector2.ZERO
var _shots := 0
var _mats := {}
var _puff_mesh: SphereMesh
var _tracer_mesh: BoxMesh
var _hole_mesh: QuadMesh
var _holes: Array = []

func _ready() -> void:
	add_to_group("player")
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.4
	cap.height = 1.8
	cs.shape = cap
	add_child(cs)
	head = Node3D.new()
	head.position.y = 0.7
	add_child(head)
	camera = Camera3D.new()
	camera.fov = HIP_FOV
	camera.near = 0.03
	camera.far = 600
	head.add_child(camera)
	camera.make_current()
	_build_gun()
	_audio = AudioStreamPlayer.new()
	_audio.stream = Game.gunshot()
	_audio.max_polyphony = 6
	_audio.volume_db = -6.0
	add_child(_audio)
	_puff_mesh = SphereMesh.new()
	_puff_mesh.radius = 0.035
	_puff_mesh.height = 0.07
	_puff_mesh.radial_segments = 6
	_puff_mesh.rings = 3
	_tracer_mesh = BoxMesh.new()
	_tracer_mesh.size = Vector3(0.012, 0.012, 1.0)
	_hole_mesh = QuadMesh.new()
	_hole_mesh.size = Vector2(0.07, 0.07)
	for a in ["fire", "reload", "jump", "aim"]:
		if not InputMap.has_action(a):
			InputMap.add_action(a)
	_bind_key("fire", KEY_F)
	_bind_key("reload", KEY_R)
	_bind_key("jump", KEY_SPACE)
	_bind_key("aim", KEY_Q)

func _bind_key(action: String, key: Key) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = key
	InputMap.action_add_event(action, ev)

func _mat(key: String, color: Color, metal := 0.3, rough := 0.5) -> StandardMaterial3D:
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = metal
	m.roughness = rough
	_mats[key] = m
	return m

func _fx_mat(key: String, color: Color, energy := 2.0, alpha := 1.0) -> StandardMaterial3D:
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(color.r * energy, color.g * energy, color.b * energy, alpha)
	if alpha < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mats[key] = m
	return m

func _part(mesh: Mesh, pos: Vector3, mat: Material, rot := Vector3.ZERO, parent: Node3D = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if parent == null:
		gun.add_child(mi)
	else:
		parent.add_child(mi)
	return mi

func _bx(x: float, y: float, z: float) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = Vector3(x, y, z)
	return b

func _cyl(r: float, h: float, seg := 12) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = r
	c.bottom_radius = r
	c.height = h
	c.radial_segments = seg
	c.rings = 1
	return c

func _build_gun() -> void:
	gun = Node3D.new()
	gun.position = HIP_POS
	camera.add_child(gun)
	var black := _mat("black", Color(0.07, 0.07, 0.08), 0.5, 0.45)
	var metal := _mat("metal", Color(0.16, 0.16, 0.17), 0.8, 0.35)
	var tan := _mat("tan", Color(0.45, 0.38, 0.27), 0.0, 0.75)
	var rubber := _mat("rubber", Color(0.04, 0.04, 0.04), 0.0, 0.95)
	var x90 := Vector3(PI / 2, 0, 0)
	# upper + lower receiver
	_part(_bx(0.05, 0.05, 0.3), Vector3(0, 0.035, 0.0), black)
	_part(_bx(0.045, 0.045, 0.22), Vector3(0, -0.012, 0.02), black)
	_part(_bx(0.012, 0.02, 0.05), Vector3(0.028, 0.035, 0.05), metal)        # ejection port cover
	_part(_bx(0.02, 0.012, 0.03), Vector3(0, 0.06, 0.13), metal)             # charging handle
	# picatinny rail on top
	for i in 9:
		_part(_bx(0.03, 0.008, 0.012), Vector3(0, 0.064, -0.1 + i * 0.026), metal)
	# handguard (tan, with slots)
	_part(_bx(0.056, 0.056, 0.3), Vector3(0, 0.03, -0.3), tan)
	for i in 5:
		_part(_bx(0.058, 0.012, 0.03), Vector3(0, 0.03, -0.2 - i * 0.05), rubber)
	# barrel + flash hider
	_part(_cyl(0.011, 0.24), Vector3(0, 0.035, -0.56), metal, x90)
	_part(_cyl(0.016, 0.06, 8), Vector3(0, 0.035, -0.69), black, x90)
	# magazine (curved look: two tilted parts)
	_part(_bx(0.034, 0.12, 0.07), Vector3(0, -0.085, -0.05), black, Vector3(0.12, 0, 0))
	_part(_bx(0.034, 0.08, 0.068), Vector3(0, -0.175, -0.035), black, Vector3(0.3, 0, 0))
	# pistol grip + trigger guard
	_part(_bx(0.036, 0.11, 0.045), Vector3(0, -0.075, 0.1), rubber, Vector3(-0.35, 0, 0))
	_part(_bx(0.01, 0.01, 0.07), Vector3(0, -0.045, 0.05), black)
	# buffer tube + stock
	_part(_cyl(0.016, 0.16), Vector3(0, 0.02, 0.2), black, x90)
	_part(_bx(0.045, 0.085, 0.13), Vector3(0, 0.0, 0.3), tan)
	_part(_bx(0.048, 0.1, 0.02), Vector3(0, -0.005, 0.37), rubber)
	# red-dot sight: mount + ring (hollow, so you can look through it)
	_part(_bx(0.026, 0.02, 0.05), Vector3(0, 0.077, -0.02), black)
	var ring := TorusMesh.new()
	ring.inner_radius = 0.019
	ring.outer_radius = 0.025
	ring.rings = 24
	ring.ring_segments = 8
	_part(ring, Vector3(0, 0.093, -0.025), black, x90)
	var glass := QuadMesh.new()
	glass.size = Vector2(0.04, 0.04)
	_part(glass, Vector3(0, 0.093, -0.03), _fx_mat("glass", Color(0.5, 0.8, 1.0), 0.6, 0.12))
	# muzzle flash (two crossed additive quads) + light
	_muzzle = Node3D.new()
	_muzzle.position = Vector3(0, 0.035, -0.74)
	gun.add_child(_muzzle)
	_flash_mesh = Node3D.new()
	_muzzle.add_child(_flash_mesh)
	var fm := _fx_mat("flash", Color(1.0, 0.65, 0.25), 3.0, 0.9)
	fm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	var fq := QuadMesh.new()
	fq.size = Vector2(0.14, 0.14)
	_part(fq, Vector3.ZERO, fm, Vector3.ZERO, _flash_mesh)
	_part(fq, Vector3.ZERO, fm, Vector3(0, PI / 2, 0), _flash_mesh)
	_part(fq, Vector3.ZERO, fm, Vector3(PI / 2, 0, 0), _flash_mesh)
	_flash_mesh.visible = false
	flash = OmniLight3D.new()
	flash.light_color = Color(1, 0.72, 0.4)
	flash.omni_range = 7
	flash.light_energy = 0.0
	_muzzle.add_child(flash)

func cycle_aim() -> void:
	if dead or reloading:
		return
	aim_level = (aim_level + 1) % 3
	stats_changed.emit()

func look(delta: Vector2) -> void:
	if dead:
		return
	var sens: float = look_sensitivity * float(AIM_SENS[aim_level])
	rotate_y(deg_to_rad(-delta.x * sens))
	head.rotate_x(deg_to_rad(-delta.y * sens))
	head.rotation.x = clamp(head.rotation.x, deg_to_rad(-80), deg_to_rad(80))
	_sway += delta * 0.0005
	_sway = _sway.limit_length(0.03)

func _unhandled_input(event: InputEvent) -> void:
	# Desktop testing: right mouse button held = look
	if event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		look(event.relative)

func _physics_process(delta: float) -> void:
	if dead:
		return
	_t += delta
	if not is_on_floor():
		velocity.y -= gravity * delta
	var dir_in := move_input
	var kb := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	if kb.length() > 0.1:
		dir_in = kb
	if Input.is_action_just_pressed("jump") and is_on_floor():
		velocity.y = JUMP
	if Input.is_action_just_pressed("aim"):
		cycle_aim()
	var dir := (transform.basis * Vector3(dir_in.x, 0, dir_in.y))
	dir.y = 0
	var spd := SPEED
	if aim_level > 0:
		spd = AIM_SPEED
	elif dir_in.length() > 0.95:
		spd = SPRINT
	var target_v := dir * spd
	var accel := 14.0 if is_on_floor() else 3.0
	velocity.x = move_toward(velocity.x, target_v.x, accel * delta * spd)
	velocity.z = move_toward(velocity.z, target_v.z, accel * delta * spd)
	move_and_slide()
	moving = Vector2(velocity.x, velocity.z).length() > 0.5
	# aim blend, FOV, gun placement
	var aiming := aim_level > 0
	_aim_blend = move_toward(_aim_blend, 1.0 if aiming else 0.0, delta * 6.0)
	var fov_target: float = AIM_FOVS[aim_level]
	camera.fov = lerpf(camera.fov, fov_target, clampf(delta * 12.0, 0.0, 1.0))
	gun.visible = aim_level < 2 or _aim_blend < 0.9
	# head bob, weapon bob and sway
	var bob_amt := lerpf(1.0, 0.15, _aim_blend)
	if moving and is_on_floor():
		_bob += delta * spd * 1.7
	camera.position.y = sin(_bob) * 0.035 * bob_amt
	camera.position.x = cos(_bob * 0.5) * 0.02 * bob_amt
	_sway = _sway.move_toward(Vector2.ZERO, delta * 0.12)
	_recoil = move_toward(_recoil, 0.0, delta * 7.0)
	_kick = move_toward(_kick, 0.0, delta * deg_to_rad(9.0))
	var base := HIP_POS.lerp(ADS_POS, _aim_blend)
	var wb := Vector3(cos(_bob * 0.5) * 0.012, absf(sin(_bob)) * -0.01, 0) * bob_amt
	var sw := Vector3(-_sway.x, _sway.y, 0) * lerpf(1.0, 0.25, _aim_blend)
	gun.position = base + wb + sw + Vector3(0, 0, _recoil * lerpf(0.06, 0.03, _aim_blend))
	gun.rotation.x = _recoil * lerpf(0.1, 0.03, _aim_blend)
	gun.rotation.y = -_sway.x * 2.0
	# breathing sway while scoped
	var breath := 0.0
	if aim_level == 2:
		breath = 1.0
	camera.rotation.x = _kick + sin(_t * 1.1) * 0.0018 * breath
	camera.rotation.y = sin(_t * 0.8) * 0.0018 * breath
	flash.light_energy = move_toward(flash.light_energy, 0.0, delta * 80.0)
	if flash.light_energy <= 0.0:
		_flash_mesh.visible = false
	_cooldown -= delta
	if (firing or Input.is_action_pressed("fire")) and _cooldown <= 0.0:
		_shoot()
	if Input.is_action_just_pressed("reload"):
		reload()

func _spread() -> float:
	match aim_level:
		1:
			return 0.003
		2:
			return 0.0008
	return 0.035 if moving else 0.016

func _shoot() -> void:
	if reloading:
		return
	if ammo <= 0:
		reload()
		return
	ammo -= 1
	_shots += 1
	_cooldown = 0.09
	_recoil = 1.0
	flash.light_energy = 5.0
	_flash_mesh.visible = true
	_flash_mesh.rotation.z = randf() * TAU
	_flash_mesh.scale = Vector3.ONE * randf_range(0.7, 1.2)
	_audio.pitch_scale = randf_range(0.92, 1.05)
	_audio.play()
	# recoil: permanent climb + transient kick + horizontal wander
	var r := lerpf(1.0, 0.55, _aim_blend)
	head.rotation.x += deg_to_rad(0.22 * r)
	_kick += deg_to_rad(0.55 * r)
	rotate_y(deg_to_rad(randf_range(-0.18, 0.18) * r))
	var from := camera.global_position
	var s := _spread()
	var spread := Vector3(randf_range(-s, s), randf_range(-s, s), 0)
	var fwd := (-camera.global_transform.basis.z + camera.global_transform.basis * spread).normalized()
	var q := PhysicsRayQueryParameters3D.create(from, from + fwd * 300.0)
	q.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	var end_p := from + fwd * 300.0
	if hit:
		end_p = hit.position
		var c = hit.collider
		var n: Vector3 = hit.normal
		if c and c.has_method("take_damage"):
			var head_shot: bool = hit.position.y > c.global_position.y + 0.55
			c.take_damage(85.0 if head_shot else 28.0)
			hit_confirmed.emit(head_shot)
			_puff(hit.position, n, true)
		else:
			_puff(hit.position, n, false)
			_hole(hit.position, n)
	if _shots % 3 == 0 and aim_level < 2:
		_tracer(_muzzle.global_position, end_p)
	stats_changed.emit()

func _scene() -> Node:
	return get_tree().current_scene

func _puff(p: Vector3, n: Vector3, blood: bool) -> void:
	var cp := CPUParticles3D.new()
	cp.one_shot = true
	cp.amount = 12 if blood else 10
	cp.lifetime = 0.45
	cp.explosiveness = 1.0
	cp.mesh = _puff_mesh
	cp.direction = n
	cp.spread = 40.0
	cp.initial_velocity_min = 1.0
	cp.initial_velocity_max = 3.5
	cp.gravity = Vector3(0, -7.0, 0)
	cp.scale_amount_min = 0.6
	cp.scale_amount_max = 1.6
	cp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if blood:
		cp.material_override = _mat("blood", Color(0.45, 0.02, 0.02), 0.0, 0.6)
	else:
		cp.material_override = _mat("dust", Color(0.72, 0.63, 0.48), 0.0, 1.0)
	_scene().add_child(cp)
	cp.global_position = p + n * 0.05
	cp.emitting = true
	get_tree().create_timer(1.0).timeout.connect(cp.queue_free)

func _orient(node: Node3D, p: Vector3, n: Vector3) -> void:
	var up := Vector3.UP
	if absf(n.dot(Vector3.UP)) > 0.95:
		up = Vector3.FORWARD
	node.look_at_from_position(p, p - n, up)

func _hole(p: Vector3, n: Vector3) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = _hole_mesh
	mi.material_override = _mat("hole", Color(0.05, 0.04, 0.03), 0.0, 1.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_scene().add_child(mi)
	_orient(mi, p + n * 0.012, n)
	_holes.append(mi)
	if _holes.size() > 40:
		var old: Node = _holes.pop_front()
		if is_instance_valid(old):
			old.queue_free()

func _tracer(a: Vector3, b: Vector3) -> void:
	var length := a.distance_to(b)
	if length < 2.0:
		return
	var mi := MeshInstance3D.new()
	mi.mesh = _tracer_mesh
	mi.material_override = _fx_mat("tracer", Color(1.0, 0.8, 0.45), 4.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_scene().add_child(mi)
	var mid := (a + b) * 0.5
	var d := (b - a).normalized()
	var up := Vector3.UP
	if absf(d.dot(Vector3.UP)) > 0.95:
		up = Vector3.FORWARD
	mi.look_at_from_position(mid, b, up)
	mi.scale = Vector3(1, 1, length)
	get_tree().create_timer(0.05).timeout.connect(mi.queue_free)

func reload() -> void:
	if reloading or ammo == MAG or reserve <= 0 or dead:
		return
	reloading = true
	aim_level = 0
	stats_changed.emit()
	var clk := AudioStreamPlayer.new()
	clk.stream = Game.click()
	clk.volume_db = -4.0
	add_child(clk)
	clk.play()
	clk.finished.connect(clk.queue_free)
	var tw := create_tween()
	tw.tween_property(gun, "rotation:z", 0.7, 0.35)
	tw.tween_interval(1.1)
	tw.tween_property(gun, "rotation:z", 0.0, 0.35)
	await tw.finished
	var need := MAG - ammo
	var take := mini(need, reserve)
	ammo += take
	reserve -= take
	reloading = false
	stats_changed.emit()

func take_damage(amount: float) -> void:
	if dead:
		return
	health -= amount
	_kick += deg_to_rad(1.2)
	stats_changed.emit()
	if health <= 0:
		health = 0
		dead = true
		died.emit()

func heal_full() -> void:
	health = 100.0
	reserve = maxi(reserve, 150)
	stats_changed.emit()
