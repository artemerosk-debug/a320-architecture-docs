extends SceneTree

const FlightDynamics = preload("res://scripts/flight_dynamics.gd")

func _initialize() -> void:
    var sim = FlightDynamics.new()
    sim.reset("runway")
    var controls := {
        "roll": 0.0,
        "pitch": 0.0,
        "rudder": 0.0,
        "throttle": 1.0,
        "brake": false,
        "assist": true
    }
    var takeoff_seen := false
    var finite_state := true

    for step_index in range(120 * 60):
        if sim.airspeed > 48.0:
            controls["pitch"] = 0.14
        sim.step(1.0 / 120.0, controls)
        if not is_finite(sim.position.x) or not is_finite(sim.position.y) or not is_finite(sim.position.z):
            finite_state = false
            break
        if not is_finite(sim.velocity.length()):
            finite_state = false
            break
        if not sim.on_ground:
            takeoff_seen = true
            break
        if sim.crashed:
            break

    print("SKYHAWK smoke test: IAS %.1f kt, altitude %.1f m, phase %s" % [sim.indicated_airspeed, sim.position.y, sim.phase])
    if not finite_state:
        push_error("Flight state produced a non-finite value.")
        quit(1)
        return
    if sim.crashed:
        push_error("Aircraft crashed during runway acceleration: " + sim.phase)
        quit(1)
        return
    if not takeoff_seen:
        push_error("Aircraft did not become airborne in the 60-second takeoff test.")
        quit(1)
        return
    if float(sim.get_telemetry()["airspeed"]) < 65.0 or absf(sim.angle_of_attack_degrees) >= 15.0:
        push_error("Takeoff occurred below the expected test envelope.")
        quit(1)
        return

    var initial_bank: float = sim.bank_degrees
    for step_index in range(120 * 4):
        sim.step(1.0 / 120.0, {
            "roll": 0.30,
            "pitch": 0.0,
            "rudder": 0.0,
            "throttle": 0.75,
            "brake": false,
            "assist": true
        })
    if not is_finite(sim.bank_degrees) or absf(sim.bank_degrees - initial_bank) < 0.1 or absf(sim.bank_degrees) > 30.0:
        push_error("Aileron input did not create a measurable bank response.")
        quit(1)
        return

    print("PASS: runway acceleration, liftoff, finite state, and roll authority.")
    quit(0)
