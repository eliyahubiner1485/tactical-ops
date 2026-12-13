extends CharacterBody3D
## First-person soldier: movement, look, rifle (hitscan), health, ammo.

signal died
signal stats_changed

const SPEED := 6.0
const SPRINT := 9.0
const JUMP := 4.5
const MAG := 30

var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var health := 100.0
var ammo := MAG
var reserve := 150
var reloading := false
var dead := false

# Set by the HUD (touch) or keyboard/mouse
var move_input := Vector2.ZERO
var firing := false
var look_sensitivity := 0.18

var head: Node3D
var camera: Camera3D
var gun: Node3D
var flash: OmniLight3D
var _cooldown := 0.0
var _recoil := 0.0
var _bob := 0.0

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
	camera.fov = 75
	camera.far = 300
	head.add_child(camera)
	camera.make_current()
	_build_gun()
	for a in ["fire", "reload", "jump"]:
		if not InputMap.has_action(a):
			InputMap.add_action(a)
	_bind_key("fire", KEY_F)
	_bind_key("reload", KEY_R)
	_bind_key("jump", KEY_SPACE)

func _bind_key(action: String, key: Key) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = key
	InputMap.action_add_event(action, ev)

func _part(size: Vector3, pos: Vector3, color: Color, metal := 0.6) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = metal
	m.roughness = 0.45
	bm.material = m
	mi.mesh = bm
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gun.add_child(mi)

func _build_gun() -> void:
	gun = Node3D.new()
	gun.position = Vector3(0.28, -0.25, -0.55)
	camera.add_child(gun)
	var dark := Color(0.12, 0.12, 0.13)
	_part(Vector3(0.07, 0.11, 0.55), Vector3(0, 0, 0), dark)            # receiver
	_part(Vector3(0.03, 0.03, 0.4), Vector3(0, 0.02, -0.45), dark)      # barrel
	_part(Vector3(0.05, 0.16, 0.07), Vector3(0, -0.12, -0.05), dark)    # magazine
	_part(Vector3(0.05, 0.12, 0.06), Vector3(0, -0.1, 0.17), Color(0.3, 0.24, 0.16), 0.0) # grip
	_part(Vector3(0.06, 0.09, 0.22), Vector3(0, -0.01, 0.36), Color(0.3, 0.24, 0.16), 0.0) # stock
	_part(Vector3(0.04, 0.05, 0.14), Vector3(0, 0.09, -0.02), dark)     # sight
	flash = OmniLight3D.new()
	flash.position = Vector3(0, 0.02, -0.7)
	flash.light_color = Color(1, 0.75, 0.4)
	flash.omni_range = 6
	flash.light_energy = 0.0
	gun.add_child(flash)

func look(delta: Vector2) -> void:
	if dead:
		return
	rotate_y(deg_to_rad(-delta.x * look_sensitivity))
	head.rotate_x(deg_to_rad(-delta.y * look_sensitivity))
	head.rotation.x = clamp(head.rotation.x, deg_to_rad(-80), deg_to_rad(80))

func _unhandled_input(event: InputEvent) -> void:
	# Desktop testing: right mouse button held = look
	if event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		look(event.relative)

func _physics_process(delta: float) -> void:
	if dead:
		return
	if not is_on_floor():
		velocity.y -= gravity * delta
	var dir_in := move_input
	var kb := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	if kb.length() > 0.1:
		dir_in = kb
	if Input.is_action_just_pressed("jump") and is_on_floor():
		velocity.y = JUMP
	var dir := (transform.basis * Vector3(dir_in.x, 0, dir_in.y))
	dir.y = 0
	var spd := SPRINT if dir_in.length() > 0.95 else SPEED
	velocity.x = dir.x * spd
	velocity.z = dir.z * spd
	move_and_slide()
	# Head bob + recoil recovery
	if dir_in.length() > 0.1 and is_on_floor():
		_bob += delta * spd * 1.6
	camera.position.y = sin(_bob) * 0.04
	_recoil = move_toward(_recoil, 0.0, delta * 6.0)
	gun.position.z = -0.55 + _recoil * 0.08
	gun.rotation.x = _recoil * 0.12
	flash.light_energy = move_toward(flash.light_energy, 0.0, delta * 60.0)
	_cooldown -= delta
	if (firing or Input.is_action_pressed("fire")) and _cooldown <= 0.0:
		_shoot()
	if Input.is_action_just_pressed("reload"):
		reload()

func _shoot() -> void:
	if reloading:
		return
	if ammo <= 0:
		reload()
		return
	ammo -= 1
	_cooldown = 0.1
	_recoil = 1.0
	flash.light_energy = 4.0
	head.rotation.x += deg_to_rad(0.4)
	var from := camera.global_position
	var spread := Vector3(randf_range(-0.01, 0.01), randf_range(-0.01, 0.01), 0)
	var fwd := -camera.global_transform.basis.z + camera.global_transform.basis * spread
	var q := PhysicsRayQueryParameters3D.create(from, from + fwd.normalized() * 200.0)
	q.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit:
		var c = hit.collider
		if c and c.has_method("take_damage"):
			var head_shot: bool = hit.position.y > c.global_position.y + 0.55
			c.take_damage(60.0 if head_shot else 25.0)
		_impact(hit.position)
	stats_changed.emit()

func _impact(p: Vector3) -> void:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.05
	sm.height = 0.1
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(1, 0.8, 0.4)
	m.emission_enabled = true
	m.emission = Color(1, 0.6, 0.2)
	sm.material = m
	mi.mesh = sm
	get_tree().current_scene.add_child(mi)
	mi.global_position = p
	get_tree().create_timer(0.15).timeout.connect(mi.queue_free)

func reload() -> void:
	if reloading or ammo == MAG or reserve <= 0 or dead:
		return
	reloading = true
	stats_changed.emit()
	var tw := create_tween()
	tw.tween_property(gun, "rotation:z", 0.6, 0.4)
	tw.tween_interval(1.0)
	tw.tween_property(gun, "rotation:z", 0.0, 0.4)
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
	stats_changed.emit()
	if health <= 0:
		health = 0
		dead = true
		died.emit()

func heal_full() -> void:
	health = 100.0
	reserve = maxi(reserve, 120)
	stats_changed.emit()
