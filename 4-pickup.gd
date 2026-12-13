extends Area3D
## Intel briefcase the player collects: glowing case + tall blue light beam.

signal collected

var _mesh: MeshInstance3D
var _t := 0.0

func _ready() -> void:
	add_to_group("intel")
	var cs := CollisionShape3D.new()
	var sh := SphereShape3D.new()
	sh.radius = 1.6
	cs.shape = sh
	add_child(cs)
	_mesh = MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.6, 0.42, 0.18)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.15, 0.35, 0.8)
	m.emission_enabled = true
	m.emission = Color(0.2, 0.55, 1.0)
	m.emission_energy_multiplier = 1.5
	bm.material = m
	_mesh.mesh = bm
	add_child(_mesh)
	var beam := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.35
	cm.bottom_radius = 0.35
	cm.height = 30.0
	var bmat := StandardMaterial3D.new()
	bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bmat.albedo_color = Color(0.3, 0.65, 1.0, 0.35)
	bmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	cm.material = bmat
	beam.mesh = cm
	beam.position.y = 15.0
	add_child(beam)
	var l := OmniLight3D.new()
	l.light_color = Color(0.3, 0.6, 1)
	l.omni_range = 5
	l.light_energy = 2.0
	l.position.y = 0.8
	add_child(l)
	var f := SystemFont.new()
	f.font_names = PackedStringArray(["Noto Sans Hebrew", "Roboto", "sans-serif"])
	var lab := Label3D.new()
	lab.font = f
	lab.text = "מודיעין"
	lab.font_size = 56
	lab.outline_size = 12
	lab.modulate = Color(0.45, 0.75, 1.0)
	lab.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lab.no_depth_test = true
	lab.fixed_size = true
	lab.pixel_size = 0.0006
	lab.position.y = 1.6
	add_child(lab)
	body_entered.connect(_on_body)

func _process(delta: float) -> void:
	_t += delta
	_mesh.rotation.y += delta * 1.5
	_mesh.position.y = 0.5 + sin(_t * 2.5) * 0.15

func _on_body(b: Node) -> void:
	if b.is_in_group("player"):
		collected.emit()
		queue_free()
