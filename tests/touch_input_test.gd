extends SceneTree

const FlightHud = preload("res://scripts/flight_hud.gd")

var last_controls: Dictionary = {}
var gear_requests := 0
var flaps_requests := 0
var camera_requests := 0
var pause_requests := 0
var last_start_mode := ""

func _initialize() -> void:
    call_deferred("_run")

func _run() -> void:
    var holder := Control.new()
    holder.size = Vector2(390.0, 844.0)
    get_root().add_child(holder)

    var hud = FlightHud.new()
    holder.add_child(hud)
    await process_frame
    hud.size = Vector2(390.0, 844.0)
    hud.controls_changed.connect(_on_controls_changed)
    hud.gear_requested.connect(_on_gear_requested)
    hud.flaps_requested.connect(_on_flaps_requested)
    hud.camera_requested.connect(_on_camera_requested)
    hud.pause_requested.connect(_on_pause_requested)
    hud.start_requested.connect(_on_start_requested)

    # Verify the start menu route before activating flight controls.
    hud.set_menu_visible(true)
    var runway_button: Rect2 = hud.call("_start_runway_rect")
    hud.call("_touch_start", 10, runway_button.get_center())
    if last_start_mode != "runway":
        _fail("Runway start button did not emit the runway scenario.")
        return

    hud.set_menu_visible(false)
    var layout: Dictionary = hud.call("_layout")
    var stick_center: Vector2 = layout["joystick_center"]
    var stick_radius: float = layout["joystick_radius"]
    var throttle_rect: Rect2 = layout["throttle_rect"]

    # Two independent touch identifiers: fly-stick and throttle at the same time.
    hud.call("_touch_start", 0, stick_center)
    hud.call("_touch_start", 1, Vector2(throttle_rect.position.x + throttle_rect.size.x * 0.5, throttle_rect.end.y - 2.0))
    hud.call("_touch_move", 0, stick_center + Vector2(stick_radius * 0.35, -stick_radius * 0.40))
    hud.call("_touch_move", 1, Vector2(throttle_rect.position.x + throttle_rect.size.x * 0.5, throttle_rect.position.y + 2.0))

    if float(last_controls.get("roll", 0.0)) < 0.30:
        _fail("Virtual stick did not produce the expected roll input.")
        return
    if float(last_controls.get("pitch", 0.0)) < 0.35:
        _fail("Upward stick drag did not command nose-up pitch.")
        return
    if float(last_controls.get("throttle", 0.0)) < 0.95:
        _fail("Throttle rail did not reach near-full thrust.")
        return

    # Releasing the stick must not release the second finger's throttle setting.
    hud.call("_touch_end", 0)
    if absf(float(last_controls.get("roll", 1.0))) > 0.001 or absf(float(last_controls.get("pitch", 1.0))) > 0.001:
        _fail("Flight stick did not re-centre on release.")
        return
    if float(last_controls.get("throttle", 0.0)) < 0.95:
        _fail("Releasing the flight stick also changed the throttle finger.")
        return
    hud.call("_touch_end", 1)

    # Hold-to-activate brakes and rudder, then verify release.
    var brake_rect: Rect2 = layout["brake_rect"]
    hud.call("_touch_start", 2, brake_rect.get_center())
    if not bool(last_controls.get("brake", false)):
        _fail("Brake did not activate on touch.")
        return
    hud.call("_touch_end", 2)
    if bool(last_controls.get("brake", true)):
        _fail("Brake did not release when touch ended.")
        return

    var rudder_rect: Rect2 = layout["rudder_left_rect"]
    hud.call("_touch_start", 3, rudder_rect.get_center())
    if float(last_controls.get("rudder", 0.0)) > -0.9:
        _fail("Left rudder touch was not mapped to negative yaw.")
        return
    hud.call("_touch_end", 3)
    if absf(float(last_controls.get("rudder", 1.0))) > 0.001:
        _fail("Rudder did not release when touch ended.")
        return

    hud.call("_touch_start", 4, (layout["gear_rect"] as Rect2).get_center())
    hud.call("_touch_start", 5, (layout["flaps_rect"] as Rect2).get_center())
    hud.call("_touch_start", 6, (layout["camera_rect"] as Rect2).get_center())
    if gear_requests != 1 or flaps_requests != 1 or camera_requests != 1:
        _fail("One or more aircraft system buttons did not emit their signal.")
        return

    print("PASS: runway menu, multitouch stick/throttle, stick recenter, brakes, rudder, gear, flaps and camera.")
    quit(0)

func _on_controls_changed(value: Dictionary) -> void:
    last_controls = value.duplicate()

func _on_gear_requested() -> void:
    gear_requests += 1

func _on_flaps_requested() -> void:
    flaps_requests += 1

func _on_camera_requested() -> void:
    camera_requests += 1

func _on_pause_requested() -> void:
    pause_requests += 1

func _on_start_requested(mode: String) -> void:
    last_start_mode = mode

func _fail(message: String) -> void:
    push_error(message)
    quit(1)
