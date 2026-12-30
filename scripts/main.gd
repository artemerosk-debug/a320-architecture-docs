extends Node3D

const FlightDynamics = preload("res://scripts/flight_dynamics.gd")
const AircraftVisual = preload("res://scripts/aircraft_visual.gd")
const FlightHud = preload("res://scripts/flight_hud.gd")

var flight = FlightDynamics.new()
var aircraft: Node3D
var camera: Camera3D
var hud: Control
var camera_mode := 0
var current_controls := {
    "roll": 0.0,
    "pitch": 0.0,
    "rudder": 0.0,
    "throttle": 0.12,
    "brake": false,
    "assist": true
}
var _telemetry_timer := 0.0
var _keyboard_flaps_latch := false
var _keyboard_gear_latch := false
var _keyboard_camera_latch := false

func _ready() -> void:
    _build_environment()
    _build_airport()

    aircraft = AircraftVisual.new()
    add_child(aircraft)
    aircraft.position = flight.position
    aircraft.quaternion = flight.attitude

    camera = Camera3D.new()
    camera.current = true
    camera.fov = 68.0
    camera.near = 0.12
    camera.far = 12000.0
    add_child(camera)
    camera.global_position = Vector3(0.0, 10.0, 28.0)
    camera.look_at(Vector3(0.0, 2.0, 1180.0), Vector3.UP)

    var canvas := CanvasLayer.new()
    add_child(canvas)
    hud = FlightHud.new()
    canvas.add_child(hud)
    hud.controls_changed.connect(_on_controls_changed)
    hud.start_requested.connect(_on_start_requested)
    hud.gear_requested.connect(_on_gear_requested)
    hud.flaps_requested.connect(_on_flaps_requested)
    hud.camera_requested.connect(_on_camera_requested)
    hud.pause_requested.connect(_on_pause_requested)
    hud.reset_requested.connect(_on_reset_requested)
    hud.set_telemetry(flight.get_telemetry())
    hud.set_menu_visible(true)

func _physics_process(delta: float) -> void:
    _read_keyboard_shortcuts()
    if not flight.paused and not flight.crashed:
        var controls: Dictionary = current_controls.duplicate()
        _apply_keyboard_axes(controls)
        flight.step(delta, controls)
        aircraft.position = flight.position
        aircraft.quaternion = flight.attitude
        aircraft.update_animation(flight.engine_spool * 100.0, flight.flaps_degrees, controls, delta)
        aircraft.set_gear_visible(flight.gear_down)

    _telemetry_timer += delta
    if _telemetry_timer >= 0.05:
        _telemetry_timer = 0.0
        hud.set_telemetry(flight.get_telemetry())
    _update_camera(delta)

func _read_keyboard_shortcuts() -> void:
    if Input.is_key_pressed(KEY_F):
        if not _keyboard_flaps_latch:
            flight.cycle_flaps()
            _keyboard_flaps_latch = true
    else:
        _keyboard_flaps_latch = false

    if Input.is_key_pressed(KEY_G):
        if not _keyboard_gear_latch:
            flight.toggle_gear()
            _keyboard_gear_latch = true
    else:
        _keyboard_gear_latch = false

    if Input.is_key_pressed(KEY_C):
        if not _keyboard_camera_latch:
            _on_camera_requested()
            _keyboard_camera_latch = true
    else:
        _keyboard_camera_latch = false

func _apply_keyboard_axes(controls: Dictionary) -> void:
    if Input.is_key_pressed(KEY_A):
        controls["roll"] = -0.55
    elif Input.is_key_pressed(KEY_D):
        controls["roll"] = 0.55
    if Input.is_key_pressed(KEY_W):
        controls["pitch"] = 0.22
    elif Input.is_key_pressed(KEY_S):
        controls["pitch"] = -0.22
    if Input.is_key_pressed(KEY_Q):
        controls["rudder"] = -0.4
    elif Input.is_key_pressed(KEY_E):
        controls["rudder"] = 0.4
    if Input.is_key_pressed(KEY_SHIFT):
        controls["throttle"] = 1.0
    elif Input.is_key_pressed(KEY_CTRL):
        controls["throttle"] = 0.0
    if Input.is_key_pressed(KEY_SPACE):
        controls["brake"] = true

func _update_camera(delta: float) -> void:
    if camera == null or flight == null:
        return
    var forward: Vector3 = flight.attitude * Vector3.FORWARD
    var up: Vector3 = flight.attitude * Vector3.UP
    var target_position: Vector3
    var look_target: Vector3
    if camera_mode == 0:
        target_position = flight.position + flight.attitude * Vector3(0.0, 8.8, 27.0)
        look_target = flight.position + forward * 30.0 + Vector3.UP * 1.8
    else:
        target_position = flight.position + flight.attitude * Vector3(0.0, 1.65, -5.2)
        look_target = target_position + forward * 180.0
    var blend := 1.0 - exp(-5.0 * maxf(delta, 0.0))
    camera.global_position = camera.global_position.lerp(target_position, blend)
    camera.look_at(look_target, up)

func _on_controls_changed(controls: Dictionary) -> void:
    current_controls = controls.duplicate()

func _on_start_requested(mode: String) -> void:
    flight.reset(mode)
    current_controls["throttle"] = flight.throttle
    current_controls["roll"] = 0.0
    current_controls["pitch"] = 0.0
    current_controls["rudder"] = 0.0
    current_controls["brake"] = false
    aircraft.position = flight.position
    aircraft.quaternion = flight.attitude
    aircraft.set_gear_visible(flight.gear_down)
    hud.set_menu_visible(false)
    hud.set_paused(false)

func _on_gear_requested() -> void:
    flight.toggle_gear()

func _on_flaps_requested() -> void:
    flight.cycle_flaps()

func _on_camera_requested() -> void:
    camera_mode = (camera_mode + 1) % 2

func _on_pause_requested() -> void:
    flight.paused = not flight.paused
    hud.set_paused(flight.paused)

func _on_reset_requested() -> void:
    flight.reset("runway")
    flight.paused = true
    hud.set_paused(false)
    hud.set_menu_visible(true)

func _build_environment() -> void:
    var world_environment := WorldEnvironment.new()
    var environment := Environment.new()
    environment.background_mode = Environment.BG_SKY

    var sky := Sky.new()
    var sky_material := ProceduralSkyMaterial.new()
    sky_material.sky_top_color = Color(0.10, 0.25, 0.44)
    sky_material.sky_horizon_color = Color(0.62, 0.77, 0.84)
    sky_material.ground_bottom_color = Color(0.10, 0.15, 0.17)
    sky_material.ground_horizon_color = Color(0.48, 0.58, 0.58)
    sky_material.sun_angle_max = 18.0
    sky.sky_material = sky_material
    environment.sky = sky
    environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
    environment.ambient_light_energy = 0.65
    environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
    environment.fog_enabled = true
    environment.fog_light_color = Color(0.54, 0.68, 0.75)
    environment.fog_density = 0.00010
    world_environment.environment = environment
    add_child(world_environment)

    var sun := DirectionalLight3D.new()
    sun.rotation_degrees = Vector3(-43.0, -28.0, 0.0)
    sun.light_energy = 1.25
    sun.shadow_enabled = true
    sun.directional_shadow_max_distance = 450.0
    add_child(sun)

func _new_material(color: Color, metallic: float = 0.0, roughness: float = 0.8) -> StandardMaterial3D:
    var material := StandardMaterial3D.new()
    material.albedo_color = color
    material.metallic = metallic
    material.roughness = roughness
    return material

func _add_box(parent: Node3D, box_size: Vector3, at: Vector3, material: Material) -> MeshInstance3D:
    var mesh := BoxMesh.new()
    mesh.size = box_size
    var instance := MeshInstance3D.new()
    instance.mesh = mesh
    instance.position = at
    instance.material_override = material
    parent.add_child(instance)
    return instance

func _add_plane(parent: Node3D, plane_size: Vector2, at: Vector3, material: Material) -> MeshInstance3D:
    var mesh := PlaneMesh.new()
    mesh.size = plane_size
    var instance := MeshInstance3D.new()
    instance.mesh = mesh
    instance.position = at
    instance.material_override = material
    parent.add_child(instance)
    return instance

func _add_label(parent: Node3D, text_value: String, at: Vector3, rotation_y: float) -> void:
    var label := Label3D.new()
    label.text = text_value
    label.font_size = 128
    label.pixel_size = 0.012
    label.modulate = Color(0.94, 0.95, 0.90)
    label.position = at
    label.rotation.y = rotation_y
    parent.add_child(label)

func _build_airport() -> void:
    var grass := _new_material(Color(0.14, 0.25, 0.18), 0.0, 1.0)
    var ocean := _new_material(Color(0.025, 0.15, 0.22), 0.18, 0.35)
    var runway_material := _new_material(Color(0.09, 0.11, 0.13), 0.04, 0.92)
    var concrete := _new_material(Color(0.31, 0.34, 0.35), 0.0, 0.94)
    var white := _new_material(Color(0.90, 0.93, 0.91), 0.0, 0.68)
    var glass := _new_material(Color(0.04, 0.18, 0.23), 0.45, 0.16)
    var building := _new_material(Color(0.50, 0.56, 0.58), 0.12, 0.72)
    var light_material := _new_material(Color(0.24, 0.80, 0.98), 0.0, 0.22)

    _add_plane(self, Vector2(18000.0, 18000.0), Vector3(0.0, -2.0, 0.0), ocean)
    var island_mesh := CylinderMesh.new()
    island_mesh.top_radius = 3600.0
    island_mesh.bottom_radius = 3600.0
    island_mesh.height = 1.6
    var island := MeshInstance3D.new()
    island.mesh = island_mesh
    island.scale = Vector3(1.0, 1.0, 0.83)
    island.position = Vector3(0.0, -1.05, 0.0)
    island.material_override = grass
    add_child(island)

    _add_plane(self, Vector2(86.0, 3400.0), Vector3(0.0, -0.035, 0.0), runway_material)
    _add_plane(self, Vector2(124.0, 440.0), Vector3(0.0, -0.02, 1130.0), concrete)
    _add_plane(self, Vector2(124.0, 440.0), Vector3(0.0, -0.02, -1130.0), concrete)

    _add_box(self, Vector3(0.34, 0.045, 3380.0), Vector3(-39.5, 0.012, 0.0), white)
    _add_box(self, Vector3(0.34, 0.045, 3380.0), Vector3(39.5, 0.012, 0.0), white)
    for z in range(-1450, 1451, 72):
        _add_box(self, Vector3(0.42, 0.05, 27.0), Vector3(0.0, 0.014, float(z)), white)
    for z in [1540.0, -1540.0]:
        for x in range(-30, 31, 7):
            _add_box(self, Vector3(1.0, 0.05, 30.0), Vector3(float(x), 0.014, z), white)
    _add_label(self, "36", Vector3(0.0, 0.08, 1510.0), 0.0)
    _add_label(self, "18", Vector3(0.0, 0.08, -1510.0), PI)

    _add_plane(self, Vector2(260.0, 520.0), Vector3(0.0, -0.015, 1070.0), concrete)
    _add_plane(self, Vector2(22.0, 430.0), Vector3(130.0, -0.025, 1050.0), concrete)
    _add_box(self, Vector3(220.0, 22.0, 55.0), Vector3(0.0, 11.0, 1390.0), building)
    _add_box(self, Vector3(190.0, 1.0, 58.0), Vector3(0.0, 22.3, 1390.0), runway_material)
    for x in range(-90, 91, 30):
        _add_box(self, Vector3(20.0, 8.0, 0.8), Vector3(float(x), 11.0, 1361.8), glass)

    var tower := Node3D.new()
    tower.position = Vector3(148.0, 0.0, 1320.0)
    add_child(tower)
    _add_box(tower, Vector3(12.0, 34.0, 12.0), Vector3(0.0, 17.0, 0.0), building)
    _add_box(tower, Vector3(20.0, 5.0, 19.0), Vector3(0.0, 36.0, 0.0), glass)
    _add_box(tower, Vector3(22.0, 1.3, 21.0), Vector3(0.0, 39.0, 0.0), white)

    for i in range(3):
        var x := -210.0 - float(i) * 58.0
        _add_box(self, Vector3(48.0, 18.0, 42.0), Vector3(x, 9.0, 1260.0), building)
        _add_box(self, Vector3(51.0, 1.2, 45.0), Vector3(x, 18.7, 1260.0), runway_material)

    for z in range(-1500, 1501, 150):
        for x in [-42.5, 42.5]:
            var lamp_mesh := SphereMesh.new()
            lamp_mesh.radius = 0.16
            lamp_mesh.height = 0.32
            var lamp := MeshInstance3D.new()
            lamp.mesh = lamp_mesh
            lamp.position = Vector3(x, 0.22, float(z))
            lamp.material_override = light_material
            add_child(lamp)

    var hill_material := _new_material(Color(0.19, 0.30, 0.23), 0.0, 1.0)
    for hill_index in range(8):
        var hill := MeshInstance3D.new()
        var hill_mesh := SphereMesh.new()
        hill_mesh.radial_segments = 16
        hill_mesh.rings = 8
        hill.mesh = hill_mesh
        var angle := TAU * float(hill_index) / 8.0
        var radius := 2700.0 + float(hill_index % 3) * 220.0
        hill.position = Vector3(cos(angle) * radius, 105.0 + float(hill_index % 2) * 45.0, sin(angle) * radius)
        hill.scale = Vector3(520.0, 180.0 + float(hill_index % 3) * 45.0, 640.0)
        hill.material_override = hill_material
        add_child(hill)

    var cloud_material := StandardMaterial3D.new()
    cloud_material.albedo_color = Color(0.86, 0.91, 0.94, 0.72)
    cloud_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    cloud_material.roughness = 1.0
    for cloud_index in range(9):
        var cloud := Node3D.new()
        cloud.position = Vector3(-1500.0 + float(cloud_index) * 370.0, 850.0 + float(cloud_index % 3) * 90.0, -1600.0 - float(cloud_index % 4) * 560.0)
        add_child(cloud)
        for puff_index in range(4):
            var puff := MeshInstance3D.new()
            var sphere := SphereMesh.new()
            sphere.radial_segments = 12
            sphere.rings = 8
            puff.mesh = sphere
            puff.scale = Vector3(110.0 + float(puff_index) * 14.0, 25.0 + float(puff_index % 2) * 8.0, 48.0)
            puff.position = Vector3(float(puff_index) * 82.0 - 104.0, float(puff_index % 2) * 11.0, float(puff_index % 3) * 23.0)
            puff.material_override = cloud_material
            cloud.add_child(puff)
