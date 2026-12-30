class_name SkyhawkAircraft
extends RigidBody3D

const FlightModel = preload("res://scripts/flight_model.gd")

@export var wing_area: float = 16.2
@export var max_thrust: float = 18500.0
@export var control_authority: float = 1.0

var throttle: float = 0.18
var pitch_input: float = 0.0
var roll_input: float = 0.0
var yaw_input: float = 0.0
var flaps: float = 0.0
var gear_down: bool = true
var brakes: bool = false

var airspeed: float = 0.0
var angle_of_attack: float = 0.0
var vertical_speed: float = 0.0
var indicated_g: float = 1.0

var _previous_vertical_speed: float = 0.0
var _last_gear_down := true
var _gear_colliders: Array[CollisionShape3D] = []
var _gear_visuals: Array[MeshInstance3D] = []
var _camera_pivot: Node3D
var _visual_root: Node3D

func _ready() -> void:
	mass = 1120.0
	gravity_scale = 1.0
	linear_damp = 0.015
	angular_damp = 1.35
	can_sleep = false
	var surface_material := PhysicsMaterial.new()
	surface_material.friction = 1.15
	surface_material.bounce = 0.0
	physics_material_override = surface_material
	continuous_cd = true
	contact_monitor = true
	max_contacts_reported = 8
	_build_aircraft()

func _physics_process(delta: float) -> void:
	if gear_down != _last_gear_down:
		for collider in _gear_colliders:
			collider.disabled = not gear_down
		for visual in _gear_visuals:
			visual.visible = gear_down
		_last_gear_down = gear_down

	var local_velocity := global_basis.inverse() * linear_velocity
	airspeed = linear_velocity.length()
	vertical_speed = linear_velocity.y
	var forward_speed := maxf(-local_velocity.z, 0.1)
	angle_of_attack = FlightModel.angle_of_attack(local_velocity)

	var altitude := maxf(global_position.y, 0.0)
	var density := 1.225 * exp(-altitude / 8500.0)
	var dynamic_pressure := FlightModel.dynamic_pressure(airspeed, density)
	var cl := FlightModel.lift_coefficient(angle_of_attack, flaps)

	var lift := dynamic_pressure * wing_area * cl
	var lift_direction := FlightModel.lift_direction(local_velocity)
	var local_lift := lift_direction * lift
	var cd := FlightModel.drag_coefficient(cl, flaps)
	var drag := dynamic_pressure * wing_area * cd
	var local_drag := -local_velocity.normalized() * drag if airspeed > 0.5 else Vector3.ZERO

	var thrust := max_thrust * clampf(throttle, 0.0, 1.0)
	var local_thrust := Vector3(0.0, 0.0, -thrust)
	var total_local_force := local_lift + local_drag + local_thrust
	apply_central_force(global_basis * total_local_force)

	var speed_factor := clampf(airspeed / 65.0, 0.18, 1.35)
	var pitch_torque := pitch_input * 5200.0 * speed_factor * control_authority
	var roll_torque := roll_input * 7200.0 * speed_factor * control_authority
	var yaw_torque := yaw_input * 2600.0 * speed_factor * control_authority
	var local_torque := Vector3(pitch_torque, -yaw_torque, -roll_torque)
	apply_torque(global_basis * local_torque)

	if gear_down and brakes and get_contact_count() > 0:
		var ground_velocity := Vector3(linear_velocity.x, 0.0, linear_velocity.z)
		if ground_velocity.length() > 0.5:
			apply_central_force(-ground_velocity.normalized() * 9000.0)

	if delta > 0.0:
		indicated_g = clampf((vertical_speed - _previous_vertical_speed) / (9.81 * delta) + 1.0, -2.0, 5.0)
	_previous_vertical_speed = vertical_speed

func _build_aircraft() -> void:
	_add_body_collider(Vector3(1.05, 0.95, 9.2), Vector3(0.0, 0.0, 0.0))
	_add_body_collider(Vector3(14.8, 0.24, 2.15), Vector3(0.0, -0.04, -0.2))
	_add_body_collider(Vector3(5.0, 0.18, 1.0), Vector3(0.0, 0.36, 4.0))

	_visual_root = Node3D.new()
	_visual_root.name = "AircraftVisual"
	add_child(_visual_root)

	var fuselage_mat := _material(Color(0.82, 0.86, 0.88), 0.28, 0.18)
	var wing_mat := _material(Color(0.72, 0.77, 0.80), 0.32, 0.12)
	var accent_mat := _material(Color(0.04, 0.16, 0.27), 0.35, 0.1)
	var glass_mat := _material(Color(0.035, 0.12, 0.19), 0.12, 0.32)

	_add_box("Fuselage", Vector3(0.0, 0.0, 0.0), Vector3(1.05, 1.0, 10.0), fuselage_mat)
	_add_box("MainWing", Vector3(0.0, 0.0, -0.25), Vector3(15.5, 0.22, 2.25), wing_mat)
	_add_box("Tailplane", Vector3(0.0, 0.42, 4.0), Vector3(5.1, 0.16, 1.15), wing_mat)
	_add_box("Fin", Vector3(0.0, 1.25, 3.9), Vector3(0.22, 1.9, 1.55), accent_mat)
	_add_box("Nose", Vector3(0.0, -0.03, -5.0), Vector3(0.78, 0.78, 1.15), fuselage_mat)
	_add_box("Cockpit", Vector3(0.0, 0.56, -2.55), Vector3(0.82, 0.48, 1.65), glass_mat)
	_add_box("LeftEngine", Vector3(-3.2, -0.48, -0.3), Vector3(0.82, 0.82, 2.0), accent_mat)
	_add_box("RightEngine", Vector3(3.2, -0.48, -0.3), Vector3(0.82, 0.82, 2.0), accent_mat)
	_add_box("LeftWingTip", Vector3(-7.65, 0.0, -0.2), Vector3(0.28, 0.25, 1.0), accent_mat)
	_add_box("RightWingTip", Vector3(7.65, 0.0, -0.2), Vector3(0.28, 0.25, 1.0), accent_mat)

	_add_gear(Vector3(-3.0, -0.85, 1.1))
	_add_gear(Vector3(3.0, -0.85, 1.1))
	_add_gear(Vector3(0.0, -0.75, -4.1))

func _add_body_collider(dimensions: Vector3, pos: Vector3) -> void:
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = dimensions
	collider.shape = shape
	collider.position = pos
	add_child(collider)

func _add_gear(pos: Vector3) -> void:
	var wheel_collider := CollisionShape3D.new()
	var wheel_shape := SphereShape3D.new()
	wheel_shape.radius = 0.34
	wheel_collider.shape = wheel_shape
	wheel_collider.position = pos
	wheel_collider.disabled = not gear_down
	add_child(wheel_collider)
	_gear_colliders.append(wheel_collider)

	var wheel := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.34
	mesh.bottom_radius = 0.34
	mesh.height = 0.18
	wheel.mesh = mesh
	wheel.position = pos
	wheel.rotation_degrees.z = 90.0
	wheel.visible = gear_down
	wheel.material_override = _material(Color(0.035, 0.04, 0.045), 0.9, 0.0)
	_visual_root.add_child(wheel)
	_gear_visuals.append(wheel)

func _add_box(label: String, pos: Vector3, size: Vector3, mat: Material) -> void:
	var node := MeshInstance3D.new()
	node.name = label
	var mesh := BoxMesh.new()
	mesh.size = size
	node.mesh = mesh
	node.position = pos
	node.material_override = mat
	_visual_root.add_child(node)

func _material(color: Color, roughness: float, metallic: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = roughness
	mat.metallic = metallic
	return mat
