class_name SkyhawkFlightModel
extends RefCounted

const STALL_ANGLE := deg_to_rad(15.0)
const LIFT_SLOPE := 4.7
const BASE_LIFT_COEFFICIENT := 0.28

static func angle_of_attack(local_velocity: Vector3) -> float:
	return atan2(-local_velocity.y, maxf(-local_velocity.z, 0.1))

static func dynamic_pressure(speed: float, air_density: float) -> float:
	return 0.5 * air_density * speed * speed

static func lift_coefficient(angle: float, flap_fraction: float = 0.0) -> float:
	var coefficient := BASE_LIFT_COEFFICIENT + LIFT_SLOPE * angle
	if absf(angle) > STALL_ANGLE:
		var stall_factor := clampf(1.0 - (absf(angle) - STALL_ANGLE) * 2.2, 0.22, 1.0)
		coefficient *= stall_factor
	return clampf(coefficient + flap_fraction * 0.38, -0.85, 1.45)

static func drag_coefficient(lift_coefficient_value: float, flap_fraction: float = 0.0) -> float:
	return 0.032 + 0.055 * lift_coefficient_value * lift_coefficient_value + flap_fraction * 0.045

static func lift_direction(local_velocity: Vector3) -> Vector3:
	if local_velocity.length_squared() < 0.25:
		return Vector3.UP
	return Vector3.RIGHT.cross(local_velocity).normalized()
