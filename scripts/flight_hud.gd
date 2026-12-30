extends Control

signal controls_changed(controls: Dictionary)
signal start_requested(mode: String)
signal gear_requested
signal flaps_requested
signal camera_requested
signal pause_requested
signal reset_requested

var menu_visible := true
var paused_overlay := false
var telemetry: Dictionary = {}
var stick := Vector2.ZERO
var throttle_value := 0.12
var rudder_value := 0.0
var brake_value := false
var _font: Font
var _stick_id := -1
var _throttle_id := -1
var _rudder_id := -1
var _brake_id := -1
var _mouse_active := false

func _ready() -> void:
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    mouse_filter = Control.MOUSE_FILTER_STOP
    _font = ThemeDB.fallback_font
    queue_redraw()

func set_telemetry(data: Dictionary) -> void:
    telemetry = data
    throttle_value = clampf(float(data.get("throttle", throttle_value * 100.0)) / 100.0, 0.0, 1.0)
    if bool(data.get("crashed", false)):
        paused_overlay = true
    queue_redraw()

func set_menu_visible(value: bool) -> void:
    menu_visible = value
    queue_redraw()

func set_paused(value: bool) -> void:
    paused_overlay = value
    queue_redraw()

func _layout() -> Dictionary:
    var w := size.x
    var h := size.y
    var short_side := minf(w, h)
    var joystick_radius := clampf(short_side * 0.17, 58.0, 82.0)
    var joystick_center := Vector2(clampf(w * 0.16, 86.0, 124.0), h - maxf(joystick_radius, 62.0) - 72.0)
    var rail_width := 28.0
    var throttle_rect := Rect2(w - rail_width - 24.0, h * 0.30, rail_width, h * 0.38)
    var button_width := clampf(w * 0.145, 52.0, 72.0)
    var button_height := 42.0
    var gap := 9.0
    var center_x := w * 0.53
    var row_one_y := h - 58.0
    var row_two_y := h - 108.0
    var gear_rect := Rect2(center_x - button_width - gap, row_one_y - button_height, button_width, button_height)
    var flaps_rect := Rect2(center_x, row_one_y - button_height, button_width, button_height)
    var camera_rect := Rect2(center_x + button_width + gap, row_one_y - button_height, button_width, button_height)
    var rudder_left_rect := Rect2(center_x - button_width - gap, row_two_y - button_height, button_width, button_height)
    var rudder_right_rect := Rect2(center_x, row_two_y - button_height, button_width, button_height)
    var brake_rect := Rect2(center_x + button_width + gap, row_two_y - button_height, button_width, button_height)
    var pause_rect := Rect2(w - 76.0, 17.0, 58.0, 38.0)
    return {
        "joystick_center": joystick_center,
        "joystick_radius": joystick_radius,
        "throttle_rect": throttle_rect,
        "gear_rect": gear_rect,
        "flaps_rect": flaps_rect,
        "camera_rect": camera_rect,
        "rudder_left_rect": rudder_left_rect,
        "rudder_right_rect": rudder_right_rect,
        "brake_rect": brake_rect,
        "pause_rect": pause_rect
    }

func _draw() -> void:
    if _font == null:
        return
    var w := size.x
    var h := size.y
    var layout := _layout()
    var panel := Color(0.012, 0.035, 0.052, 0.78)
    var panel_alt := Color(0.018, 0.055, 0.075, 0.92)
    var edge := Color(0.18, 0.48, 0.57, 0.78)
    var white := Color(0.90, 0.95, 0.97)
    var muted := Color(0.48, 0.67, 0.73)
    var cyan := Color(0.18, 0.84, 0.90)
    var amber := Color(1.0, 0.68, 0.28)
    var red := Color(1.0, 0.31, 0.26)

    # Glass-style flight data panel.
    var strip := Rect2(14.0, 14.0, maxf(258.0, w - 105.0), 67.0)
    draw_rect(strip, panel, true)
    draw_rect(strip, edge, false, 1.0)
    draw_string(_font, Vector2(26.0, 32.0), "SKYHAWK   /   FLIGHT SYSTEMS", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 11, muted)

    var values := [
        ["IAS", "%03d KT" % int(telemetry.get("airspeed", 0.0))],
        ["ALT", "%05d FT" % int(telemetry.get("altitude_ft", 0.0))],
        ["V/S", "%+05d" % int(telemetry.get("vertical_speed_fpm", 0.0))],
        ["HDG", "%03d°" % int(telemetry.get("heading", 0.0))]
    ]
    var usable := maxf(244.0, strip.size.x - 24.0)
    var card_width := usable / 4.0
    for index in range(values.size()):
        var x := 26.0 + card_width * float(index)
        draw_string(_font, Vector2(x, 49.0), values[index][0], HORIZONTAL_ALIGNMENT_LEFT, -1.0, 9, muted)
        draw_string(_font, Vector2(x, 71.0), values[index][1], HORIZONTAL_ALIGNMENT_LEFT, -1.0, 14, white)

    var phase := str(telemetry.get("phase", "SYSTEM STANDBY"))
    var phase_color := red if bool(telemetry.get("crashed", false)) else (amber if bool(telemetry.get("stall", false)) else cyan)
    draw_string(_font, Vector2(w - 91.0, 34.0), phase, HORIZONTAL_ALIGNMENT_RIGHT, 80.0, 10, phase_color)

    # Compact attitude reference and flight-path data.
    var attitude_center := Vector2(w * 0.50, 128.0)
    draw_arc(attitude_center, 42.0, 0.0, TAU, 48, edge, 2.0, true)
    draw_line(attitude_center + Vector2(-26.0, 0.0), attitude_center + Vector2(26.0, 0.0), muted, 1.0, true)
    draw_line(attitude_center + Vector2(0.0, -25.0), attitude_center + Vector2(0.0, 25.0), muted, 1.0, true)
    draw_circle(attitude_center, 3.5, cyan)
    draw_string(_font, attitude_center + Vector2(-62.0, 61.0), "P %+.1f°    B %+.1f°" % [float(telemetry.get("pitch", 0.0)), float(telemetry.get("bank", 0.0))], HORIZONTAL_ALIGNMENT_LEFT, 140.0, 10, white)

    # Engine and airframe status strip.
    var engine_panel := Rect2(14.0, 91.0, 148.0, 68.0)
    draw_rect(engine_panel, panel, true)
    draw_rect(engine_panel, edge, false, 1.0)
    draw_string(_font, Vector2(24.0, 108.0), "ENGINE N1", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 9, muted)
    draw_string(_font, Vector2(24.0, 132.0), "%02d%%" % int(telemetry.get("engine", 0.0)), HORIZONTAL_ALIGNMENT_LEFT, -1.0, 17, white)
    draw_string(_font, Vector2(92.0, 132.0), "THR %02d%%" % int(throttle_value * 100.0), HORIZONTAL_ALIGNMENT_LEFT, -1.0, 10, cyan)
    draw_string(_font, Vector2(24.0, 150.0), "FLAPS %02d°   GEAR %s" % [int(telemetry.get("flaps", 0)), "DN" if bool(telemetry.get("gear_down", true)) else "UP"], HORIZONTAL_ALIGNMENT_LEFT, 138.0, 9, muted)

    if bool(telemetry.get("stall", false)):
        _draw_warning(Rect2(w * 0.39, 188.0, w * 0.22, 30.0), "STALL", red)
    elif bool(telemetry.get("crashed", false)):
        _draw_warning(Rect2(w * 0.34, 188.0, w * 0.32, 30.0), "FLIGHT TERMINATED", red)

    # On-screen flight stick, throttle rail, and system keys.
    var jc: Vector2 = layout["joystick_center"]
    var jr: float = layout["joystick_radius"]
    draw_circle(jc, jr + 10.0, Color(0.0, 0.01, 0.02, 0.26))
    draw_arc(jc, jr, 0.0, TAU, 64, edge, 2.0, true)
    draw_arc(jc, jr * 0.55, 0.0, TAU, 48, Color(0.24, 0.54, 0.61, 0.46), 1.0, true)
    draw_line(jc + Vector2(-jr, 0.0), jc + Vector2(jr, 0.0), Color(0.25, 0.52, 0.59, 0.40), 1.0)
    draw_line(jc + Vector2(0.0, -jr), jc + Vector2(0.0, jr), Color(0.25, 0.52, 0.59, 0.40), 1.0)
    var stick_pos := jc + stick * jr * 0.70
    draw_circle(stick_pos, 18.0, Color(0.035, 0.40, 0.48, 0.94))
    draw_arc(stick_pos, 18.0, 0.0, TAU, 32, cyan, 2.0, true)
    draw_string(_font, jc + Vector2(-50.0, jr + 26.0), "ROLL / PITCH", HORIZONTAL_ALIGNMENT_LEFT, 105.0, 9, muted)

    var throttle_rect: Rect2 = layout["throttle_rect"]
    draw_rect(throttle_rect, panel, true)
    draw_rect(throttle_rect, edge, false, 1.0)
    var fill_height := (throttle_rect.size.y - 8.0) * throttle_value
    var fill := Rect2(throttle_rect.position.x + 4.0, throttle_rect.end.y - 4.0 - fill_height, throttle_rect.size.x - 8.0, fill_height)
    draw_rect(fill, Color(0.06, 0.58, 0.66, 0.92), true)
    var knob_y := throttle_rect.position.y + (1.0 - throttle_value) * throttle_rect.size.y
    draw_line(Vector2(throttle_rect.position.x - 6.0, knob_y), Vector2(throttle_rect.end.x + 6.0, knob_y), white, 3.0)
    draw_string(_font, Vector2(throttle_rect.position.x - 10.0, throttle_rect.position.y - 10.0), "THR", HORIZONTAL_ALIGNMENT_LEFT, 54.0, 9, muted)
    draw_string(_font, Vector2(throttle_rect.position.x - 11.0, throttle_rect.end.y + 18.0), "%02d%%" % int(throttle_value * 100.0), HORIZONTAL_ALIGNMENT_LEFT, 56.0, 10, white)

    _draw_button(layout["rudder_left_rect"], "RUD ◀", false, muted)
    _draw_button(layout["rudder_right_rect"], "RUD ▶", false, muted)
    _draw_button(layout["brake_rect"], "BRAKE", brake_value, amber)
    _draw_button(layout["gear_rect"], "GEAR", bool(telemetry.get("gear_down", true)), cyan)
    _draw_button(layout["flaps_rect"], "FLAPS %d" % int(telemetry.get("flaps", 0)), false, white)
    _draw_button(layout["camera_rect"], "VIEW", false, white)
    _draw_button(layout["pause_rect"], "Ⅱ", paused_overlay, white)

    if menu_visible:
        _draw_start_menu(panel_alt, edge, white, muted, cyan)
    elif paused_overlay:
        _draw_pause_menu(panel_alt, edge, white, muted, cyan)

func _draw_warning(rect: Rect2, label: String, color: Color) -> void:
    draw_rect(rect, Color(0.12, 0.02, 0.015, 0.86), true)
    draw_rect(rect, color, false, 1.3)
    draw_string(_font, rect.position + Vector2(0.0, rect.size.y * 0.68), label, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, 13, color)

func _draw_button(rect_value: Variant, label: String, active: bool, accent: Color) -> void:
    var rect: Rect2 = rect_value
    var fill := Color(0.008, 0.035, 0.052, 0.86)
    if active:
        fill = Color(0.035, 0.24, 0.28, 0.95)
    draw_rect(rect, fill, true)
    draw_rect(rect, accent, false, 1.2)
    draw_string(_font, rect.position + Vector2(0.0, rect.size.y * 0.64), label, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, 9, accent)

func _panel_rect() -> Rect2:
    var width := minf(size.x * 0.84, 640.0)
    var height := 270.0
    return Rect2((size.x - width) * 0.5, (size.y - height) * 0.5, width, height)

func _draw_start_menu(panel: Color, edge: Color, white: Color, muted: Color, cyan: Color) -> void:
    draw_rect(Rect2(Vector2.ZERO, size), Color(0.003, 0.012, 0.022, 0.60), true)
    var rect := _panel_rect()
    draw_rect(rect, panel, true)
    draw_rect(rect, edge, false, 1.5)
    draw_string(_font, rect.position + Vector2(24.0, 44.0), "SKYHAWK", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 30, white)
    draw_string(_font, rect.position + Vector2(26.0, 70.0), "FLIGHT DYNAMICS LAB   /   BUILD 02", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 10, muted)
    draw_string(_font, rect.position + Vector2(26.0, 101.0), "Выбери сценарий. Управление находится прямо на экране.", HORIZONTAL_ALIGNMENT_LEFT, rect.size.x - 52.0, 12, white)
    _draw_button(_start_runway_rect(), "RUNWAY START", true, cyan)
    _draw_button(_start_air_rect(), "AIRBORNE", false, white)
    _draw_button(_start_free_rect(), "FREE FLIGHT", false, white)
    draw_string(_font, rect.position + Vector2(26.0, rect.size.y - 18.0), "Educational flight model - not a certified training device", HORIZONTAL_ALIGNMENT_LEFT, rect.size.x - 52.0, 9, muted)

func _draw_pause_menu(panel: Color, edge: Color, white: Color, muted: Color, cyan: Color) -> void:
    draw_rect(Rect2(Vector2.ZERO, size), Color(0.003, 0.012, 0.022, 0.50), true)
    var rect := _panel_rect()
    draw_rect(rect, panel, true)
    draw_rect(rect, edge, false, 1.5)
    var crashed := bool(telemetry.get("crashed", false))
    var title := "FLIGHT TERMINATED" if crashed else "SIMULATION PAUSED"
    draw_string(_font, rect.position + Vector2(24.0, 48.0), title, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 23, Color(1.0, 0.32, 0.26) if crashed else white)
    draw_string(_font, rect.position + Vector2(26.0, 78.0), str(telemetry.get("phase", "")), HORIZONTAL_ALIGNMENT_LEFT, rect.size.x - 52.0, 11, muted)
    _draw_button(_resume_rect(), "RESUME", true, cyan)
    _draw_button(_reset_rect(), "RESTART RUNWAY", false, white)
    _draw_button(_menu_free_rect(), "FREE FLIGHT", false, white)

func _start_runway_rect() -> Rect2:
    var p := _panel_rect()
    var width := (p.size.x - 66.0) / 3.0
    return Rect2(p.position.x + 24.0, p.position.y + 132.0, width, 54.0)

func _start_air_rect() -> Rect2:
    var p := _panel_rect()
    var width := (p.size.x - 66.0) / 3.0
    return Rect2(p.position.x + 33.0 + width, p.position.y + 132.0, width, 54.0)

func _start_free_rect() -> Rect2:
    var p := _panel_rect()
    var width := (p.size.x - 66.0) / 3.0
    return Rect2(p.position.x + 42.0 + width * 2.0, p.position.y + 132.0, width, 54.0)

func _resume_rect() -> Rect2:
    var p := _panel_rect()
    return Rect2(p.position.x + 24.0, p.position.y + 132.0, (p.size.x - 66.0) / 3.0, 54.0)

func _reset_rect() -> Rect2:
    var p := _panel_rect()
    var width := (p.size.x - 66.0) / 3.0
    return Rect2(p.position.x + 33.0 + width, p.position.y + 132.0, width, 54.0)

func _menu_free_rect() -> Rect2:
    var p := _panel_rect()
    var width := (p.size.x - 66.0) / 3.0
    return Rect2(p.position.x + 42.0 + width * 2.0, p.position.y + 132.0, width, 54.0)

func _gui_input(event: InputEvent) -> void:
    if event is InputEventScreenTouch:
        if event.pressed:
            _touch_start(event.index, event.position)
        else:
            _touch_end(event.index)
        accept_event()
    elif event is InputEventScreenDrag:
        _touch_move(event.index, event.position)
        accept_event()
    elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
        if event.pressed:
            _mouse_active = true
            _touch_start(-99, event.position)
        else:
            _mouse_active = false
            _touch_end(-99)
        accept_event()
    elif event is InputEventMouseMotion and _mouse_active:
        _touch_move(-99, event.position)
        accept_event()

func _touch_start(identifier: int, point: Vector2) -> void:
    if menu_visible:
        if _start_runway_rect().has_point(point):
            menu_visible = false
            start_requested.emit("runway")
        elif _start_air_rect().has_point(point):
            menu_visible = false
            start_requested.emit("air")
        elif _start_free_rect().has_point(point):
            menu_visible = false
            start_requested.emit("free")
        queue_redraw()
        return

    if paused_overlay:
        if _resume_rect().has_point(point):
            if not bool(telemetry.get("crashed", false)):
                paused_overlay = false
                pause_requested.emit()
        elif _reset_rect().has_point(point):
            paused_overlay = false
            reset_requested.emit()
        elif _menu_free_rect().has_point(point):
            paused_overlay = false
            menu_visible = false
            start_requested.emit("free")
        queue_redraw()
        return

    var layout := _layout()
    var rect: Rect2
    rect = layout["pause_rect"]
    if rect.has_point(point):
        pause_requested.emit()
    else:
        rect = layout["gear_rect"]
        if rect.has_point(point):
            gear_requested.emit()
        else:
            rect = layout["flaps_rect"]
            if rect.has_point(point):
                flaps_requested.emit()
            else:
                rect = layout["camera_rect"]
                if rect.has_point(point):
                    camera_requested.emit()
                else:
                    rect = layout["brake_rect"]
                    if rect.has_point(point):
                        _brake_id = identifier
                        brake_value = true
                        _emit_controls()
                    else:
                        rect = layout["rudder_left_rect"]
                        if rect.has_point(point):
                            _rudder_id = identifier
                            rudder_value = -1.0
                            _emit_controls()
                        else:
                            rect = layout["rudder_right_rect"]
                            if rect.has_point(point):
                                _rudder_id = identifier
                                rudder_value = 1.0
                                _emit_controls()
                            else:
                                var center: Vector2 = layout["joystick_center"]
                                var radius: float = layout["joystick_radius"]
                                if (point - center).length() <= radius * 1.45 and point.x < size.x * 0.43:
                                    _stick_id = identifier
                                    _update_stick(point, layout)
                                else:
                                    rect = layout["throttle_rect"]
                                    if rect.grow(18.0).has_point(point):
                                        _throttle_id = identifier
                                        _update_throttle(point, layout)
    queue_redraw()

func _touch_move(identifier: int, point: Vector2) -> void:
    var layout := _layout()
    if identifier == _stick_id:
        _update_stick(point, layout)
    elif identifier == _throttle_id:
        _update_throttle(point, layout)
    queue_redraw()

func _touch_end(identifier: int) -> void:
    if identifier == _stick_id:
        _stick_id = -1
        stick = Vector2.ZERO
    if identifier == _throttle_id:
        _throttle_id = -1
    if identifier == _rudder_id:
        _rudder_id = -1
        rudder_value = 0.0
    if identifier == _brake_id:
        _brake_id = -1
        brake_value = false
    _emit_controls()
    queue_redraw()

func _update_stick(point: Vector2, layout: Dictionary) -> void:
    var center: Vector2 = layout["joystick_center"]
    var radius: float = layout["joystick_radius"]
    stick = ((point - center) / radius).limit_length(1.0)
    _emit_controls()

func _update_throttle(point: Vector2, layout: Dictionary) -> void:
    var rect: Rect2 = layout["throttle_rect"]
    throttle_value = clampf(1.0 - (point.y - rect.position.y) / rect.size.y, 0.0, 1.0)
    _emit_controls()

func _emit_controls() -> void:
    controls_changed.emit({
        "roll": stick.x,
        "pitch": -stick.y,
        "rudder": rudder_value,
        "throttle": throttle_value,
        "brake": brake_value,
        "assist": true
    })
