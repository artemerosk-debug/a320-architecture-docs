extends Node3D

var fan_nodes: Array[Node3D] = []
var flap_nodes: Array[Node3D] = []
var aileron_nodes: Array[Node3D] = []
var gear_group: Node3D
var fan_angle := 0.0

func _ready() -> void:
    _build_aircraft()

func update_animation(engine_percent: float, flap_degrees: int, controls: Dictionary, delta: float) -> void:
    fan_angle = fposmod(fan_angle + delta * lerpf(5.0, 100.0, clampf(engine_percent / 100.0, 0.0, 1.0)), TAU)
    for index in range(fan_nodes.size()):
        fan_nodes[index].rotation.z = fan_angle * (1.0 if index == 0 else -1.0)
    var flap_angle := deg_to_rad(float(flap_degrees) * 0.48)
    for node in flap_nodes:
        node.rotation.x = flap_angle
    var aileron_input := clampf(float(controls.get("roll", 0.0)), -1.0, 1.0)
    for index in range(aileron_nodes.size()):
        aileron_nodes[index].rotation.x = deg_to_rad(13.0) * aileron_input * (1.0 if index == 0 else -1.0)

func set_gear_visible(is_down: bool) -> void:
    if gear_group != null:
        gear_group.visible = is_down

func _mat(color: Color, metallic: float = 0.0, roughness: float = 0.55) -> StandardMaterial3D:
    var material := StandardMaterial3D.new()
    material.albedo_color = color
    material.metallic = metallic
    material.roughness = roughness
    return material

func _mesh(mesh: Mesh, material: Material, parent: Node3D, at: Vector3, scale_value: Vector3 = Vector3.ONE, rotation_value: Vector3 = Vector3.ZERO) -> MeshInstance3D:
    var instance := MeshInstance3D.new()
    instance.mesh = mesh
    instance.material_override = material
    instance.position = at
    instance.scale = scale_value
    instance.rotation = rotation_value
    parent.add_child(instance)
    return instance

func _box(parent: Node3D, size: Vector3, at: Vector3, material: Material, rotation_value: Vector3 = Vector3.ZERO) -> MeshInstance3D:
    var mesh := BoxMesh.new()
    mesh.size = size
    return _mesh(mesh, material, parent, at, Vector3.ONE, rotation_value)

func _sphere(parent: Node3D, at: Vector3, scale_value: Vector3, material: Material) -> MeshInstance3D:
    var mesh := SphereMesh.new()
    mesh.radial_segments = 24
    mesh.rings = 12
    return _mesh(mesh, material, parent, at, scale_value)

func _cylinder(parent: Node3D, radius: float, height: float, at: Vector3, material: Material, rotation_value: Vector3 = Vector3.ZERO) -> MeshInstance3D:
    var mesh := CylinderMesh.new()
    mesh.top_radius = radius
    mesh.bottom_radius = radius
    mesh.height = height
    mesh.radial_segments = 24
    return _mesh(mesh, material, parent, at, Vector3.ONE, rotation_value)

func _build_aircraft() -> void:
    var white := _mat(Color(0.88, 0.91, 0.93), 0.28, 0.34)
    var belly := _mat(Color(0.12, 0.17, 0.21), 0.36, 0.48)
    var navy := _mat(Color(0.025, 0.075, 0.12), 0.25, 0.34)
    var teal := _mat(Color(0.025, 0.54, 0.64), 0.25, 0.38)
    var glass := _mat(Color(0.012, 0.045, 0.065), 0.58, 0.14)
    var metal := _mat(Color(0.45, 0.52, 0.56), 0.78, 0.26)
    var rubber := _mat(Color(0.018, 0.022, 0.026), 0.0, 0.93)
    var light := _mat(Color(0.24, 0.78, 0.95), 0.1, 0.22)

    # Narrow-body twin-engine fuselage, nose at negative Z.
    var body := CapsuleMesh.new()
    body.radius = 1.72
    body.height = 35.0
    body.radial_segments = 32
    body.rings = 12
    _mesh(body, white, self, Vector3.ZERO, Vector3.ONE, Vector3(PI / 2.0, 0.0, 0.0))
    _sphere(self, Vector3(0.0, 0.10, -16.3), Vector3(1.62, 1.48, 3.2), white)
    _sphere(self, Vector3(0.0, -0.62, 13.2), Vector3(1.50, 1.12, 4.0), belly)
    _sphere(self, Vector3(0.0, 1.18, -12.8), Vector3(1.30, 0.46, 2.6), glass)

    # Main wing and lower aerodynamic fairing.
    _box(self, Vector3(35.8, 0.44, 6.9), Vector3(0.0, -0.05, 0.0), white, Vector3(0.0, 0.0, 0.07))
    _box(self, Vector3(31.5, 0.08, 3.9), Vector3(0.0, -0.31, 0.85), belly, Vector3(0.0, 0.0, 0.07))
    for side in [-1.0, 1.0]:
        _box(self, Vector3(0.20, 1.0, 2.45), Vector3(side * 17.45, 0.64, -2.75), teal)
        _box(self, Vector3(5.2, 0.18, 1.2), Vector3(side * 11.6, -0.05, 2.75), navy)

    # Tail plane and vertical stabilizer.
    _box(self, Vector3(12.6, 0.32, 3.7), Vector3(0.0, 1.18, 14.0), white)
    _box(self, Vector3(0.62, 6.7, 5.3), Vector3(0.0, 3.38, 13.6), white, Vector3(0.12, 0.0, 0.0))
    _box(self, Vector3(0.65, 3.4, 0.22), Vector3(0.0, 5.12, 13.6), teal)

    # Twin engine nacelles and simple rotating fan faces.
    for side in [-1.0, 1.0]:
        var engine := Node3D.new()
        engine.position = Vector3(side * 7.25, -1.15, 0.55)
        add_child(engine)
        var nacelle := CapsuleMesh.new()
        nacelle.radius = 1.20
        nacelle.height = 6.4
        nacelle.radial_segments = 24
        _mesh(nacelle, belly, engine, Vector3.ZERO, Vector3.ONE, Vector3(PI / 2.0, 0.0, 0.0))
        _cylinder(engine, 1.11, 0.14, Vector3(0.0, 0.0, -3.12), glass, Vector3(PI / 2.0, 0.0, 0.0))
        var fan := Node3D.new()
        engine.add_child(fan)
        fan.position = Vector3(0.0, 0.0, -3.22)
        _cylinder(fan, 0.12, 0.10, Vector3.ZERO, metal, Vector3(PI / 2.0, 0.0, 0.0))
        for blade_index in range(12):
            var blade_pivot := Node3D.new()
            blade_pivot.rotation.z = TAU * float(blade_index) / 12.0
            fan.add_child(blade_pivot)
            _box(blade_pivot, Vector3(0.12, 0.84, 0.045), Vector3(0.0, 0.42, 0.0), metal)
        fan_nodes.append(fan)

    # Hinged flap and aileron segments; animation is driven by the flight controls.
    for side in [-1.0, 1.0]:
        var flap := Node3D.new()
        add_child(flap)
        flap.position = Vector3(side * 8.3, -0.04, 3.2)
        _box(flap, Vector3(6.6, 0.16, 1.0), Vector3.ZERO, teal)
        flap_nodes.append(flap)
        var aileron := Node3D.new()
        add_child(aileron)
        aileron.position = Vector3(side * 14.0, -0.01, 2.8)
        _box(aileron, Vector3(4.4, 0.14, 0.92), Vector3.ZERO, navy)
        aileron_nodes.append(aileron)

    # Landing gear group toggles as a unit for this first build.
    gear_group = Node3D.new()
    add_child(gear_group)
    for side in [-1.0, 1.0]:
        _cylinder(gear_group, 0.13, 1.72, Vector3(side * 5.0, -1.16, 1.5), metal)
        _cylinder(gear_group, 0.59, 0.30, Vector3(side * 5.0, -2.10, 1.5), rubber, Vector3(0.0, 0.0, PI / 2.0))
    _cylinder(gear_group, 0.12, 2.0, Vector3(0.0, -1.24, -12.6), metal)
    _cylinder(gear_group, 0.43, 0.25, Vector3(0.0, -2.26, -12.6), rubber, Vector3(0.0, 0.0, PI / 2.0))

    # Navigation and anti-collision lights.
    _sphere(self, Vector3(-17.7, 0.28, -2.8), Vector3(0.15, 0.15, 0.15), teal)
    _sphere(self, Vector3(17.7, 0.28, -2.8), Vector3(0.15, 0.15, 0.15), light)
    _sphere(self, Vector3(0.0, 2.1, 12.8), Vector3(0.14, 0.14, 0.14), teal)
