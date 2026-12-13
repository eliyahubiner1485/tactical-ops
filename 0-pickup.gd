extends Area3D
## Intel briefcase the player collects.

signal collected

var _mesh: MeshInstance3D
var _t := 0.0

func _ready() -> void:
	var cs := CollisionShape3D.new()
	var sh := SphereShape3D.new()
	sh.radius = 1.3
	cs.shape = sh
	add_child(cs)
	_mesh = MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.5, 0.35, 0.15)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.15, 0.25, 0.45)
	m.emission_enabled = true
	m.emission = Color(0.2, 0.5, 1.0)
	m.emission_energy_multiplier = 0.6
	bm.material = m
	_mesh.mesh = bm
	add_child(_mesh)
	var l := OmniLight3D.new()
	l.light_color = Color(0.3, 0.6, 1)
	l.omni_range = 3
	l.light_energy = 1.2
	add_child(l)
	body_entered.connect(_on_body)

func _process(delta: float) -> void:
	_t += delta
	_mesh.rotation.y += delta * 1.5
	_mesh.position.y = 0.3 + sin(_t * 2.5) * 0.12

func _on_body(b: Node) -> void:
	if b.is_in_group("player"):
		collected.emit()
		queue_free()
