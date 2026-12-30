extends Node3D

const AircraftScript = preload("res://scripts/aircraft.gd")
const HudScript = preload("res://scripts/mobile_hud.gd")

var aircraft: SkyhawkAircraft
var hud: SkyhawkMobileHUD
var chase_camera: Camera3D
var cockpit_camera: Camera3D
var cockpit_view := false
var paused := false
var hud_label: Label
var warning_label: Label
var _camera_smooth := Vector3.ZERO

func _ready() -> void:
	_build_environment()
	_spawn_aircraft()
	_build_hud()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _process(delta: float) -> void:
	if aircraft == null:
		return
	if hud != null:
		aircraft.pitch_input = -hud.stick.y
		aircraft.roll_input = hud.stick.x
		aircraft.throttle = hud.throttle_value
		aircraft.flaps = hud.flaps_value
		aircraft.gear_down = hud.gear_is_down
		aircraft.brakes = hud.brakes_active

	var pitch_key := Input.get_action_strength("pitch_down") - Input.get_action_strength("pitch_up")
	var roll_key := Input.get_action_strength("roll_right") - Input.get_action_strength("roll_left")
	var yaw_key := Input.get_action_strength("yaw_right") - Input.get_action_strength("yaw_left")
	var throttle_key := Input.get_action_strength("throttle_up") - Input.get_action_strength("throttle_down")
	aircraft.pitch_input = clampf(aircraft.pitch_input + pitch_key, -1.0, 1.0)
	aircraft.roll_input = clampf(aircraft.roll_input + roll_key, -1.0, 1.0)
	aircraft.yaw_input = clampf((hud.rudder_value if hud != null else 0.0) + yaw_key, -1.0, 1.0)

	if absf(throttle_key) > 0.0:
		aircraft.throttle = clampf(aircraft.throttle + throttle_key * delta * 0.35, 0.0, 1.0)
		if hud != null:
			hud.throttle_value = aircraft.throttle
			hud.queue_redraw()

	if not cockpit_view and chase_camera != null:
		var desired := aircraft.global_position + aircraft.global_basis * Vector3(0.0, 5.0, 17.0)
		_camera_smooth = _camera_smooth.lerp(desired, 1.0 - exp(-delta * 3.0))
		chase_camera.global_position = _camera_smooth
		chase_camera.look_at(aircraft.global_position + aircraft.global_basis * Vector3(0.0, 1.0, -8.0), Vector3.UP)

	if hud_label != null:
		var knots := aircraft.airspeed * 1.94384
		hud_label.text = "SKYHAWK  /  FLIGHT TEST     IAS %03d KT     ALT %04d FT     VS %+04d FT/MIN     HDG %03d°" % [
			int(knots), int(aircraft.global_position.y * 3.28084),
			int(aircraft.vertical_speed * 196.85), int(fposmod(aircraft.rotation_degrees.y + 360.0, 360.0))
		]
	if warning_label != null:
		var aoa := absf(rad_to_deg(aircraft.angle_of_attack))
		warning_label.text = "STALL WARNING" if aoa > 15.0 and aircraft.airspeed > 20.0 else ""

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		_toggle_pause()
	if event is InputEventKey and event.pressed and event.keycode == KEY_C:
		_toggle_camera()

func _build_environment() -> void:
	var world := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.08, 0.22, 0.39)
	sky_mat.sky_horizon_color = Color(0.62, 0.78, 0.88)
	sky_mat.ground_bottom_color = Color(0.12, 0.16, 0.17)
	sky_mat.ground_horizon_color = Color(0.48, 0.58, 0.59)
	sky.sky_material = sky_mat
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.0
	world.environment = env
	add_child(world)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42.0, -28.0, 0.0)
	sun.light_energy = 1.35
	sun.shadow_enabled = true
	add_child(sun)

	var ground := StaticBody3D.new()
	ground.name = "Ground"
	var ground_mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(1800.0, 1800.0)
	ground_mesh.mesh = plane
	var ground_mat := StandardMaterial3D.new()
	ground_mat.albedo_color = Color(0.18, 0.28, 0.20)
	ground_mat.roughness = 1.0
	ground_mesh.material_override = ground_mat
	ground.add_child(ground_mesh)
	var ground_shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1800.0, 1.0, 1800.0)
	ground_shape.shape = box
	ground_shape.position.y = -0.5
	ground.add_child(ground_shape)
	add_child(ground)

	var runway := MeshInstance3D.new()
	var runway_mesh := BoxMesh.new()
	runway_mesh.size = Vector3(42.0, 0.12, 1500.0)
	runway.mesh = runway_mesh
	runway.position = Vector3(0.0, 0.04, -250.0)
	var runway_mat := StandardMaterial3D.new()
	runway_mat.albedo_color = Color(0.105, 0.12, 0.135)
	runway_mat.roughness = 0.94
	runway.material_override = runway_mat
	add_child(runway)

	for z in range(-970, 470, 48):
		_add_runway_marking(Vector3(0.0, 0.112, float(z)), Vector3(0.65, 0.025, 22.0), Color(0.92, 0.92, 0.85))
	for x in [-19.0, 19.0]:
		_add_runway_marking(Vector3(x, 0.115, -250.0), Vector3(0.45, 0.025, 1500.0), Color(0.9, 0.9, 0.82))
	_add_runway_marking(Vector3(0.0, 0.116, 450.0), Vector3(32.0, 0.025, 4.0), Color(0.92, 0.92, 0.85))

func _add_runway_marking(pos: Vector3, dimensions: Vector3, color: Color) -> void:
	var mark := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = dimensions
	mark.mesh = mesh
	mark.position = pos
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mark.material_override = mat
	add_child(mark)

func _spawn_aircraft() -> void:
	aircraft = AircraftScript.new()
	aircraft.name = "SkyhawkTrainer"
	aircraft.position = Vector3(0.0, 2.2, 250.0)
	add_child(aircraft)

	var camera_pivot := Node3D.new()
	camera_pivot.name = "CameraRig"
	aircraft.add_child(camera_pivot)

	chase_camera = Camera3D.new()
	chase_camera.name = "ChaseCamera"
	chase_camera.current = true
	chase_camera.fov = 72.0
	chase_camera.position = Vector3(0.0, 5.0, 17.0)
	camera_pivot.add_child(chase_camera)

	cockpit_camera = Camera3D.new()
	cockpit_camera.name = "CockpitCamera"
	cockpit_camera.fov = 82.0
	cockpit_camera.position = Vector3(0.0, 0.78, -2.1)
	aircraft.add_child(cockpit_camera)
	_camera_smooth = aircraft.global_position + Vector3(0.0, 5.0, 17.0)

func _build_hud() -> void:
	var layer := CanvasLayer.new()
	layer.name = "HUD"
	add_child(layer)

	var top := Label.new()
	top.position = Vector2(28.0, 22.0)
	top.add_theme_font_size_override("font_size", 17)
	top.add_theme_color_override("font_color", Color(0.82, 0.95, 1.0))
	top.text = "SKYHAWK  /  FLIGHT TEST"
	layer.add_child(top)
	hud_label = top

	warning_label = Label.new()
	warning_label.position = Vector2(0.0, 104.0)
	warning_label.size = Vector2(1280.0, 42.0)
	warning_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	warning_label.add_theme_font_size_override("font_size", 24)
	warning_label.add_theme_color_override("font_color", Color(1.0, 0.28, 0.12))
	layer.add_child(warning_label)

	hud = HudScript.new()
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.camera_pressed.connect(_toggle_camera)
	hud.gear_pressed.connect(func(): aircraft.gear_down = hud.gear_is_down)
	hud.flaps_pressed.connect(func(): aircraft.flaps = hud.flaps_value)
	hud.pause_pressed.connect(_toggle_pause)
	layer.add_child(hud)

func _toggle_camera() -> void:
	cockpit_view = not cockpit_view
	if cockpit_view:
		cockpit_camera.current = true
	else:
		chase_camera.current = true

func _toggle_pause() -> void:
	paused = not paused
	get_tree().paused = paused
	if paused:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
