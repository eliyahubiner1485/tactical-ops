extends CanvasLayer
## HUD + touch controls: left stick = move, right side drag = look,
## FIRE / RELOAD / JUMP buttons. Supports multitouch.

var player: Node

var _font: SystemFont
var _title: Label
var _story: Label
var _objective: Label
var _message: Label
var _health_bar: ProgressBar
var _ammo: Label
var _overlay: Control
var _damage: ColorRect
var _last_health := 100.0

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
	_story = _label(root, 26, Vector2(-520, 0), Color(0.95, 0.95, 0.9))
	_story.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_story.position = Vector2(-420, 120)
	_story.size = Vector2(840, 160)
	_story.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_story.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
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

func _show_story(t: String) -> void:
	_story.text = t
	_story.modulate.a = 1.0
	var tw := create_tween()
	tw.tween_interval(6.0)
	tw.tween_property(_story, "modulate:a", 0.0, 1.0)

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

func _process(delta: float) -> void:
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
	# crosshair
	var c := s / 2
	var col := Color(1, 1, 1, 0.85)
	for d in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
		_overlay.draw_line(c + d * 6, c + d * 16, col, 2.0)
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

func _button(pos: Vector2, r: float, color: Color, text: String) -> void:
	_overlay.draw_circle(pos, r, color)
	_overlay.draw_arc(pos, r, 0, TAU, 48, Color(1, 1, 1, 0.6), 3.0)
	var fs := 26
	var w := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	_overlay.draw_string(_font, pos + Vector2(-w / 2, 9), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)
