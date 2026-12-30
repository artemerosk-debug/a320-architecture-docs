extends SceneTree

var failures := 0

func _initialize() -> void:
	_check(SkyhawkFlightModel.angle_of_attack(Vector3(0.0, -5.0, -40.0)) > 0.0, "positive pitch attitude produces positive AoA")
	_check(SkyhawkFlightModel.angle_of_attack(Vector3(0.0, 5.0, -40.0)) < 0.0, "negative AoA sign is preserved")
	_check(is_equal_approx(SkyhawkFlightModel.dynamic_pressure(40.0, 1.2) * 4.0, SkyhawkFlightModel.dynamic_pressure(80.0, 1.2)), "dynamic pressure scales with speed squared")

	var airflow := Vector3(0.0, -5.0, -40.0)
	var lift_direction := SkyhawkFlightModel.lift_direction(airflow)
	_check(lift_direction.y > 0.0, "normal forward flight produces upward lift")
	_check(absf(lift_direction.dot(airflow)) < 0.001, "lift direction is perpendicular to airflow")

	var clean_cl := SkyhawkFlightModel.lift_coefficient(0.0)
	var positive_aoa_cl := SkyhawkFlightModel.lift_coefficient(deg_to_rad(8.0))
	var deep_stall_cl := SkyhawkFlightModel.lift_coefficient(deg_to_rad(35.0))
	_check(positive_aoa_cl > clean_cl, "lift increases with positive AoA before stall")
	_check(deep_stall_cl < positive_aoa_cl, "deep stall degrades lift")
	_check(SkyhawkFlightModel.lift_coefficient(0.0, 1.0) > clean_cl, "flaps increase lift coefficient")

	_check(SkyhawkFlightModel.drag_coefficient(1.0) > SkyhawkFlightModel.drag_coefficient(0.0), "induced drag increases with lift")
	_check(SkyhawkFlightModel.drag_coefficient(0.0, 1.0) > SkyhawkFlightModel.drag_coefficient(0.0), "flaps add drag")

	if failures > 0:
		push_error("Flight model tests failed: %d" % failures)
		quit(1)
	else:
		print("SKYHAWK FLIGHT MODEL: all 10 checks passed")
		quit(0)

func _check(condition: bool, label: String) -> void:
	if condition:
		print("PASS: ", label)
	else:
		failures += 1
		push_error("FAIL: " + label)
