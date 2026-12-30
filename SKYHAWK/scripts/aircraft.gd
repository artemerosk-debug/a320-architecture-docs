class_name SkyhawkAircraft
extends RigidBody3D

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
var _camera_pivot: Node3D
var _visual_root: Node3D

func _ready() -> void:
	mass = 1120.0
	gravity_scale = 1.0
	linear_damp = 0.015
	angular_damp = 1.35
	can_sleep = false
	continuous_cd = true
	contact_monitor = true
	max_contacts_reported = 8
	_build_aircraft()

func _physics_process(delta: float) -> void:
	var local_velocity := global_basis.inverse() * linear_velocity
	airspeed = linear_velocity.length()
	vertical_speed = linear_velocity.y
	var forward_speed := maxf(-local_velocity.z, 0.1)
	angle_of_attack = atan2(-local_velocity.y, forward_speed)

	var altitude := maxf(global_position.y, 0.0)
	var density := 1.225 * exp(-altitude / 8500.0)
	var dynamic_pressure := 0.5 * density * airspeed * airspeed

	var stall_angle := deg_to_rad(15.0)
	var cl := 0.28 + 4.7 * angle_of_attack
	if absf(angle_of_attack) > stall_angle:
		var stall_factor := clampf(1.0 - (absf(angle_of_attack) - stall_angle) * 2.2, 0.22, 1.0)
		cl *= stall_factor
	cl = clampf(cl, -0.85, 1.45)
	cl += flaps * 0.38

	var lift := dynamic_pressure * wing_area * cl
	var lift_direction := Vector3.RIGHT.cross(local_velocity).normalized() if airspeed > 0.5 else Vector3.UP
	var local_lift := lift_direction * lift
	var cd := 0.032 + 0.055 * cl * cl + flaps * 0.045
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

	if gear_down and global_position.y < 3.2 and airspeed > 3.0:
		apply_central_force(Vector3.UP * minf((3.2 - global_position.y) * 28000.0, 65000.0))
		if brakes:
			apply_central_force(-linear_velocity.normalized() * 9000.0)

	if delta > 0.0:
		indicated_g = clampf((vertical_speed - _previous_vertical_speed) / (9.81 * delta) + 1.0, -2.0, 5.0)
	_previous_vertical_speed = vertical_speed

func _build_aircraft() -> void:
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(9.2, 1.25, 10.5)
	collider.shape = shape
	collider.position = Vector3(0.0, 0.0, 0.0)
	add_child(collider)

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

func _add_gear(pos: Vector3) -> void:
	var wheel := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.34
	mesh.bottom_radius = 0.34
	mesh.height = 0.18
	wheel.mesh = mesh
	wheel.position = pos
	wheel.rotation_degrees.z = 90.0
	wheel.material_override = _material(Color(0.035, 0.04, 0.045), 0.9, 0.0)
	_visual_root.add_child(wheel)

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
