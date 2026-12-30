extends Control
class_name SkyhawkMobileHUD

signal camera_pressed
signal gear_pressed
signal flaps_pressed
signal pause_pressed

var stick := Vector2.ZERO
var throttle_value := 0.18
var rudder_value := 0.0
var brakes_active := false
var flaps_value := 0.0
var gear_is_down := true

var _active_touch := -1
var _stick_touch := -1
var _throttle_touch := -1
var _rudder_touch := -1
var _stick_center := Vector2.ZERO
var _stick_radius := 92.0
var _size := Vector2.ZERO

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_process_input(true)

func _draw() -> void:
	_size = size
	var w := size.x
	var h := size.y
	var cyan := Color(0.22, 0.88, 0.96, 0.92)
	var white := Color(0.91, 0.96, 1.0, 0.94)
	var muted := Color(0.56, 0.72, 0.79, 0.82)
	var panel := Color(0.015, 0.07, 0.11, 0.66)

	_draw_panel(Rect2(Vector2(24, h - 222), Vector2(220, 190)), panel, cyan)
	draw_circle(Vector2(132, h - 126), _stick_radius, Color(0.03, 0.12, 0.17, 0.38))
	draw_arc(Vector2(132, h - 126), _stick_radius, 0.0, TAU, 64, muted, 2.0)
	draw_line(Vector2(132 - _stick_radius, h - 126), Vector2(132 + _stick_radius, h - 126), Color(0.6,0.8,0.85,0.28), 1.0)
	draw_line(Vector2(132, h - 126 - _stick_radius), Vector2(132, h - 126 + _stick_radius), Color(0.6,0.8,0.85,0.28), 1.0)
	draw_circle(Vector2(132, h - 126) + stick * 65.0, 27.0, Color(0.12, 0.74, 0.85, 0.9))
	draw_string(ThemeDB.fallback_font, Vector2(75, h - 18), "FLIGHT STICK", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, white)

	var tx := w - 105.0
	draw_rect(Rect2(Vector2(tx - 26, h - 284), Vector2(52, 242)), panel, true)
	draw_rect(Rect2(Vector2(tx - 5, h - 270), Vector2(10, 214)), Color(0.2,0.35,0.4,0.8), true)
	var knob_y := h - 270.0 + (1.0 - throttle_value) * 214.0
	draw_circle(Vector2(tx, knob_y), 18.0, cyan)
	draw_string(ThemeDB.fallback_font, Vector2(tx - 32, h - 300), "THR", HORIZONTAL_ALIGNMENT_CENTER, 64, 14, white)
	draw_string(ThemeDB.fallback_font, Vector2(tx - 28, h - 26), "%d%%" % int(throttle_value * 100.0), HORIZONTAL_ALIGNMENT_CENTER, 56, 13, white)

	var rudder_center := Vector2(w * 0.52, h - 54.0)
	draw_rect(Rect2(Vector2(rudder_center.x - 126.0, rudder_center.y - 17.0), Vector2(252.0, 34.0)), panel, true)
	draw_line(Vector2(rudder_center.x - 112.0, rudder_center.y), Vector2(rudder_center.x + 112.0, rudder_center.y), muted, 4.0)
	draw_circle(Vector2(rudder_center.x + rudder_value * 104.0, rudder_center.y), 13.0, cyan)
	draw_string(ThemeDB.fallback_font, Vector2(rudder_center.x - 40.0, rudder_center.y - 24.0), "RUDDER", HORIZONTAL_ALIGNMENT_CENTER, 80.0, 12, white)

	_draw_button(Rect2(Vector2(w - 300, 24), Vector2(76, 52)), "CAM", cyan)
	_draw_button(Rect2(Vector2(w - 210, 24), Vector2(76, 52)), "GEAR", white if gear_is_down else muted)
	_draw_button(Rect2(Vector2(w - 120, 24), Vector2(96, 52)), "PAUSE", white)
	_draw_button(Rect2(Vector2(w - 300, 88), Vector2(76, 52)), "FLAP", cyan if flaps_value > 0.0 else white)
	_draw_button(Rect2(Vector2(w - 210, 88), Vector2(76, 52)), "BRAKE", Color(1.0,0.55,0.25) if brakes_active else white)

func _draw_panel(rect: Rect2, color: Color, outline: Color) -> void:
	draw_rect(rect, color, true, 12.0)
	draw_rect(rect, outline, false, 2.0, true)

func _draw_button(rect: Rect2, label: String, color: Color) -> void:
	draw_rect(rect, Color(0.015, 0.07, 0.11, 0.72), true, 8.0)
	draw_rect(rect, color, false, 1.8, true)
	draw_string(ThemeDB.fallback_font, rect.position + Vector2(0, rect.size.y * 0.62), label, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, 14, color)

func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			_begin_pointer(event.index, event.position)
		else:
			_end_pointer(event.index)
	elif event is InputEventScreenDrag:
		_move_pointer(event.index, event.position)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_begin_pointer(99, event.position)
		else:
			_end_pointer(99)
	elif event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_move_pointer(99, event.position)

func _begin_pointer(index: int, pos: Vector2) -> void:
	var w := size.x
	var h := size.y
	if pos.x < w * 0.38 and pos.y > h * 0.48 and _stick_touch == -1:
		_stick_touch = index
		_update_stick(pos)
	elif pos.x > w - 160.0 and pos.y > h - 320.0 and _throttle_touch == -1:
		_throttle_touch = index
		_update_throttle(pos.y)
	elif pos.y < 80.0:
		if pos.x > w - 130.0:
			pause_pressed.emit()
		elif pos.x > w - 220.0:
			gear_is_down = not gear_is_down
			gear_pressed.emit()
		elif pos.x > w - 310.0:
			camera_pressed.emit()
		queue_redraw()
	elif pos.y < 152.0 and pos.x > w - 320.0:
		if pos.x > w - 220.0:
			brakes_active = not brakes_active
		elif pos.x > w - 310.0:
			flaps_value = 0.0 if flaps_value > 0.0 else 1.0
			flaps_pressed.emit()
		queue_redraw()
	elif pos.y > h - 120.0 and pos.x > w * 0.38 and pos.x < w * 0.75 and _rudder_touch == -1:
		_rudder_touch = index
		_update_rudder(pos.x)

func _move_pointer(index: int, pos: Vector2) -> void:
	if index == _stick_touch:
		_update_stick(pos)
	elif index == _throttle_touch:
		_update_throttle(pos.y)
	elif index == _rudder_touch:
		_update_rudder(pos.x)

func _end_pointer(index: int) -> void:
	if index == _stick_touch:
		_stick_touch = -1
		stick = Vector2.ZERO
		queue_redraw()
	if index == _throttle_touch:
		_throttle_touch = -1
	if index == _rudder_touch:
		_rudder_touch = -1
		rudder_value = 0.0
		queue_redraw()

func _update_stick(pos: Vector2) -> void:
	var center := Vector2(132.0, size.y - 126.0)
	stick = ((pos - center) / 65.0).limit_length(1.0)
	queue_redraw()

func _update_throttle(y: float) -> void:
	var top := size.y - 270.0
	var bottom := size.y - 56.0
	throttle_value = clampf(1.0 - (y - top) / (bottom - top), 0.0, 1.0)
	queue_redraw()

func _update_rudder(x: float) -> void:
	var center := size.x * 0.52
	rudder_value = clampf((x - center) / 104.0, -1.0, 1.0)
	queue_redraw()
