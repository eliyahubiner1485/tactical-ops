extends CanvasLayer
## HUD + touch controls: left stick = move, right side drag = look,
## FIRE / RELOAD / JUMP buttons. Supports multitouch.

var player: Node

var _font: SystemFont
var _title: Label
var _story: Label
var _story_title: Label
var _story_box: Control
var _story_tw: Tween
var _objective: Label
var _message: Label
var _health_bar: ProgressBar
var _ammo: Label
var _overlay: Control
var _damage: ColorRect
var _last_health := 100.0
var _hit_t := 0.0
var _hit_head := false

var _stick_idx := -1
var _stick_origin := Vector2.ZERO
var _stick_pos := Vector2.ZERO
var _look_idx := -1
var _fire_idx := -1
const STICK_R := 110.0

func _ready() -> void:
	_font = SystemFont.new()
	_font.font_names = PackedStringArray(["Noto Sans Hebrew", "Roboto", "Arial", "sans-serif"])
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	_damage = ColorRect.new()
	_damage.set_anchors_preset(Control.PRESET_FULL_RECT)
	_damage.color = Color(0.8, 0, 0, 0)
	_damage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_damage)
	_overlay = Control.new()
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.draw.connect(_draw_overlay)
	root.add_child(_overlay)
	_title = _label(root, 30, Vector2(-520, 16), Color(1, 0.85, 0.35))
	_objective = _label(root, 24, Vector2(-520, 58), Color.WHITE)
	_story_box = Control.new()
	_story_box.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_story_box.position = Vector2(-430, 110)
	_story_box.size = Vector2(860, 230)
	_story_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_story_box)
	var sbg := ColorRect.new()
	sbg.color = Color(0.05, 0.07, 0.1, 0.78)
	sbg.size = Vector2(860, 230)
	sbg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_story_box.add_child(sbg)
	var stripe := ColorRect.new()
	stripe.color = Color(1, 0.75, 0.2)
	stripe.size = Vector2(860, 6)
	stripe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_story_box.add_child(stripe)
	_story_title = _label(_story_box, 34, Vector2(20, 14), Color(1, 0.82, 0.3))
	_story_title.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_story_title.position = Vector2(20, 14)
	_story_title.size = Vector2(820, 44)
	_story_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_story = _label(_story_box, 24, Vector2(20, 64), Color(0.95, 0.95, 0.9))
	_story.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_story.position = Vector2(20, 64)
	_story.size = Vector2(820, 160)
	_story.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_story.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_story_box.modulate.a = 0.0
	_message = _label(root, 40, Vector2.ZERO, Color(1, 0.9, 0.4))
	_message.set_anchors_preset(Control.PRESET_CENTER)
	_message.position = Vector2(-450, -40)
	_message.size = Vector2(900, 80)
	_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_health_bar = ProgressBar.new()
	_health_bar.position = Vector2(24, 20)
	_health_bar.size = Vector2(260, 26)
	_health_bar.max_value = 100
	_health_bar.show_percentage = false
	var fill := StyleBoxFlat.new(); fill.bg_color = Color(0.2, 0.85, 0.35)
	var bg := StyleBoxFlat.new(); bg.bg_color = Color(0, 0, 0, 0.5)
	_health_bar.add_theme_stylebox_override("fill", fill)
	_health_bar.add_theme_stylebox_override("background", bg)
	root.add_child(_health_bar)
	_ammo = _label(root, 34, Vector2(24, 54), Color.WHITE)
	_ammo.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_ammo.position = Vector2(24, 54)
	_ammo.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_ammo.text_direction = Control.TEXT_DIRECTION_LTR
	Game.mission_changed.connect(func(t): _title.text = t)
	Game.objective_progress.connect(func(t): _objective.text = t)
	Game.story.connect(_show_story)
	if player:
		player.stats_changed.connect(_refresh)
		player.hit_confirmed.connect(_on_hit)
	_refresh()

func _label(parent: Control, size: int, pos: Vector2, color: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_override("font", _font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override("outline_size", 6)
	l.text_direction = Control.TEXT_DIRECTION_RTL
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	l.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	l.position = pos
	l.size = Vector2(500, 40)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l

func _show_story(title: String, t: String) -> void:
	_story_title.text = title
	_story.text = t
	_story_box.modulate.a = 1.0
	if _story_tw:
		_story_tw.kill()
	_story_tw = create_tween()
	_story_tw.tween_interval(9.0)
	_story_tw.tween_property(_story_box, "modulate:a", 0.0, 1.0)

func show_message(t: String) -> void:
	_message.text = t
	_message.modulate.a = 1.0

func _refresh() -> void:
	if not player:
		return
	_health_bar.value = player.health
	if player.reloading:
		_ammo.text = "RELOADING..."
	else:
		_ammo.text = "%d / %d" % [player.ammo, player.reserve]
	if player.health < _last_health:
		_damage.color.a = 0.35
	_last_health = player.health

func _on_hit(head: bool) -> void:
	_hit_t = 0.25
	_hit_head = head

func _process(delta: float) -> void:
	_hit_t = maxf(_hit_t - delta, 0.0)
	_damage.color.a = move_toward(_damage.color.a, 0.0, delta * 1.5)
	_overlay.queue_redraw()

# ---- touch layout ----
func _vp() -> Vector2:
	return get_viewport().get_visible_rect().size

func _fire_center() -> Vector2:
	var s := _vp(); return Vector2(s.x - 150, s.y - 160)
func _reload_center() -> Vector2:
	var s := _vp(); return Vector2(s.x - 300, s.y - 90)
func _jump_center() -> Vector2:
	var s := _vp(); return Vector2(s.x - 110, s.y - 330)
func _aim_center() -> Vector2:
	var s := _vp(); return Vector2(s.x - 330, s.y - 250)

func _input(event: InputEvent) -> void:
	if not player:
		return
	if event is InputEventScreenTouch:
		var p: Vector2 = event.position
		if event.pressed:
			if p.distance_to(_fire_center()) < 85:
				_fire_idx = event.index
				player.firing = true
				_look_idx = event.index   # drag on fire button also aims
			elif p.distance_to(_aim_center()) < 60:
				player.cycle_aim()
			elif p.distance_to(_reload_center()) < 55:
				player.reload()
			elif p.distance_to(_jump_center()) < 55:
				Input.action_press("jump")
				get_tree().create_timer(0.1).timeout.connect(func(): Input.action_release("jump"))
			elif p.x < _vp().x * 0.45 and _stick_idx == -1:
				_stick_idx = event.index
				_stick_origin = p
				_stick_pos = p
			elif _look_idx == -1:
				_look_idx = event.index
		else:
			if event.index == _stick_idx:
				_stick_idx = -1
				player.move_input = Vector2.ZERO
			if event.index == _fire_idx:
				_fire_idx = -1
				player.firing = false
			if event.index == _look_idx:
				_look_idx = -1
	elif event is InputEventScreenDrag:
		if event.index == _stick_idx:
			_stick_pos = event.position
			var v: Vector2 = (_stick_pos - _stick_origin) / STICK_R
			if v.length() > 1.0:
				v = v.normalized()
			player.move_input = v
		elif event.index == _look_idx:
			player.look(event.relative * 0.8)

func _draw_overlay() -> void:
	var s := _vp()
	var c := s / 2
	_draw_sight(s, c)
	_draw_minimap()
	_draw_objective_arrow()
	# joystick
	var base := _stick_origin if _stick_idx != -1 else Vector2(200, s.y - 180)
	var knob := _stick_pos if _stick_idx != -1 else base
	if knob.distance_to(base) > STICK_R:
		knob = base + (knob - base).normalized() * STICK_R
	_overlay.draw_circle(base, STICK_R, Color(1, 1, 1, 0.12))
	_overlay.draw_arc(base, STICK_R, 0, TAU, 48, Color(1, 1, 1, 0.4), 3.0)
	_overlay.draw_circle(knob, 45, Color(1, 1, 1, 0.35))
	# buttons
	_button(_fire_center(), 85, Color(0.9, 0.2, 0.15, 0.45 if _fire_idx == -1 else 0.75), "FIRE")
	_button(_reload_center(), 55, Color(0.95, 0.75, 0.2, 0.4), "R")
	_button(_jump_center(), 55, Color(0.3, 0.6, 1.0, 0.4), "JUMP")
	var al: int = player.aim_level if player else 0
	_button(_aim_center(), 60, Color(0.2, 0.8, 0.4, 0.4 if al == 0 else 0.75), ["AIM", "x1", "x4"][al])

func _button(pos: Vector2, r: float, color: Color, text: String) -> void:
	_overlay.draw_circle(pos, r, color)
	_overlay.draw_arc(pos, r, 0, TAU, 48, Color(1, 1, 1, 0.6), 3.0)
	var fs := 26
	var w := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	_overlay.draw_string(_font, pos + Vector2(-w / 2, 9), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)

# ---- minimap / objective ----
const MAP_POS := Vector2(24, 104)
const MAP_SIZE := 230.0
const MAP_SCALE := 1.6  # pixels per meter

func _yaw() -> float:
	return player.global_rotation.y if player else 0.0

func _to_map(p: Vector3) -> Vector2:
	var d: Vector3 = p - player.global_position
	var y := _yaw()
	var right := Vector2(cos(y), -sin(y))
	var fwd := Vector2(-sin(y), -cos(y))
	var v := Vector2(d.x, d.z)
	return Vector2(v.dot(right), -v.dot(fwd)) * MAP_SCALE

func _clamp_map(v: Vector2) -> Vector2:
	var h := MAP_SIZE / 2 - 6
	return Vector2(clampf(v.x, -h, h), clampf(v.y, -h, h))

func _draw_minimap() -> void:
	if not player:
		return
	var c := MAP_POS + Vector2(MAP_SIZE, MAP_SIZE) / 2
	_overlay.draw_rect(Rect2(MAP_POS, Vector2(MAP_SIZE, MAP_SIZE)), Color(0.78, 0.66, 0.45, 0.72))
	# buildings
	for r in Game.map_rects:
		var bc: Vector3 = r[0]
		var bs: Vector2 = r[1]
		var pts := PackedVector2Array()
		var far := true
		for k in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			var m := _to_map(bc + Vector3(k.x * bs.x / 2, 0, k.y * bs.y / 2))
			if absf(m.x) < MAP_SIZE / 2 and absf(m.y) < MAP_SIZE / 2:
				far = false
			pts.append(c + _clamp_map(m))
		if not far:
			_overlay.draw_colored_polygon(pts, Color(0.35, 0.3, 0.26, 0.95))
	# road (x = 0 line and z = 4 line)
	var a1 := c + _clamp_map(_to_map(Vector3(0, 0, -100)))
	var a2 := c + _clamp_map(_to_map(Vector3(0, 0, 90)))
	_overlay.draw_line(a1, a2, Color(0.2, 0.2, 0.22, 0.8), 7.0)
	# pickups
	for n in get_tree().get_nodes_in_group("intel"):
		if n is Node3D:
			_overlay.draw_circle(c + _clamp_map(_to_map(n.global_position)), 6, Color(0.2, 0.55, 1.0))
	# enemies
	for e in get_tree().get_nodes_in_group("enemies"):
		if e is Node3D and not e.get("_dead"):
			var col := Color(1.0, 0.55, 0.0) if e.get("is_boss") else Color(0.95, 0.1, 0.1)
			var rad := 8.0 if e.get("is_boss") else 5.0
			_overlay.draw_circle(c + _clamp_map(_to_map(e.global_position)), rad, col)
	# player (always center, facing up)
	var tri := PackedVector2Array([c + Vector2(0, -10), c + Vector2(7, 7), c + Vector2(-7, 7)])
	_overlay.draw_colored_polygon(tri, Color(1, 1, 1))
	_overlay.draw_rect(Rect2(MAP_POS, Vector2(MAP_SIZE, MAP_SIZE)), Color(1, 1, 1, 0.8), false, 3.0)

func _nearest_objective() -> Node3D:
	var best: Node3D = null
	var bd := INF
	for n in get_tree().get_nodes_in_group("objective"):
		if n is Node3D and is_instance_valid(n) and not n.get("_dead"):
			var d: float = n.global_position.distance_to(player.global_position)
			if d < bd:
				bd = d
				best = n
	return best

func _draw_objective_arrow() -> void:
	if not player:
		return
	var o := _nearest_objective()
	if o == null:
		return
	var m := _to_map(o.global_position)
	var ang := atan2(m.x, -m.y)
	var s := _vp()
	var c := Vector2(s.x / 2, 150)
	var dir := Vector2(sin(ang), -cos(ang))
	var side := Vector2(-dir.y, dir.x)
	var tip := c + dir * 38
	var pts := PackedVector2Array([tip, c - dir * 14 + side * 24, c - dir * 2, c - dir * 14 - side * 24])
	_overlay.draw_colored_polygon(pts, Color(1, 0.85, 0.1, 0.95))
	_overlay.draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]]), Color(0, 0, 0, 0.8), 2.0)
	var dist := int(o.global_position.distance_to(player.global_position))
	var txt := "%d m" % dist
	var w := _font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
	_overlay.draw_string_outline(_font, c + Vector2(-w / 2, 74), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, 6, Color(0, 0, 0, 0.9))
	_overlay.draw_string(_font, c + Vector2(-w / 2, 74), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(1, 0.9, 0.3))
	# highlight on minimap
	var mc := MAP_POS + Vector2(MAP_SIZE, MAP_SIZE) / 2 + _clamp_map(m)
	_overlay.draw_arc(mc, 11, 0, TAU, 24, Color(1, 0.85, 0.1), 3.0)

# ---- sights ----
func _draw_sight(s: Vector2, c: Vector2) -> void:
	var lvl: int = player.aim_level if player else 0
	var blend: float = player.get("_aim_blend") if player else 0.0
	if lvl == 2 and blend > 0.85:
		# 4x scope: black surround, glass ring, mil-dot reticle
		var r := s.y * 0.44
		var black := Color(0, 0, 0, 1)
		_overlay.draw_rect(Rect2(0, 0, c.x - r, s.y), black)
		_overlay.draw_rect(Rect2(c.x + r, 0, s.x - c.x - r, s.y), black)
		# fill corners between circle and square with thick arc
		_overlay.draw_arc(c, r + s.y * 0.2, 0, TAU, 96, black, s.y * 0.4)
		_overlay.draw_arc(c, r, 0, TAU, 96, Color(0.05, 0.05, 0.05), 10.0)
		var lc := Color(0, 0, 0, 0.9)
		_overlay.draw_line(c - Vector2(r, 0), c - Vector2(14, 0), lc, 3.0)
		_overlay.draw_line(c + Vector2(14, 0), c + Vector2(r, 0), lc, 3.0)
		_overlay.draw_line(c + Vector2(0, 14), c + Vector2(0, r), lc, 3.0)
		_overlay.draw_line(c - Vector2(0, r), c - Vector2(0, 14), lc, 1.5)
		for i in range(1, 6):
			var o := i * r / 6.0
			_overlay.draw_line(c + Vector2(o, -6), c + Vector2(o, 6), lc, 2.0)
			_overlay.draw_line(c + Vector2(-o, -6), c + Vector2(-o, 6), lc, 2.0)
			_overlay.draw_line(c + Vector2(-6, o), c + Vector2(6, o), lc, 2.0)
		_overlay.draw_circle(c, 2.5, Color(1, 0.1, 0.05))
	elif lvl == 1 and blend > 0.7:
		_overlay.draw_circle(c, 4.0, Color(1, 0.12, 0.08, 0.95))
		_overlay.draw_circle(c, 7.0, Color(1, 0.12, 0.08, 0.18))
	elif lvl == 0:
		var col := Color(1, 1, 1, 0.85)
		var gap := 6.0
		if player and player.get("moving"):
			gap = 12.0
		for d in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
			_overlay.draw_line(c + d * gap, c + d * (gap + 10), col, 2.0)
	if _hit_t > 0.0:
		var hc := Color(1, 0.2, 0.15) if _hit_head else Color(1, 1, 1)
		hc.a = _hit_t / 0.25
		for d in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			_overlay.draw_line(c + d * 8, c + d * 18, hc, 3.0)
