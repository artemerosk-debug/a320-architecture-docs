extends SceneTree

const FlightDynamics = preload("res://scripts/flight_dynamics.gd")

func _initialize() -> void:
    var sim: FlightDynamics = FlightDynamics.new()
    sim.reset("approach")
    var controls := {
        "roll": 0.0,
        "pitch": 0.0,
        "rudder": 0.0,
        "throttle": 0.23,
        "brake": false,
        "assist": true
    }

    var touchdown_seen := false
    var touchdown_sink := 0.0
    var touchdown_speed := 0.0
    var touchdown_position := Vector3.ZERO
    var stopped := false

    for step_index in range(120 * 180):
        if touchdown_seen:
            controls["throttle"] = 0.0
            controls["brake"] = true
        sim.step(1.0 / 120.0, controls)

        if sim.crashed:
            push_error("Landing scenario crashed: " + sim.phase)
            quit(1)
            return

        if sim.on_ground and not touchdown_seen:
            touchdown_seen = true
            touchdown_sink = sim.last_sink_rate
            touchdown_speed = sim.indicated_airspeed
            touchdown_position = sim.position
            print("TOUCHDOWN: %s IAS %.1f kt sink %.2f m/s pitch %.1f bank %.1f z %.1f m" % [
                sim.touchdown_quality,
                touchdown_speed,
                touchdown_sink,
                sim.pitch_degrees,
                sim.bank_degrees,
                touchdown_position.z
            ])

        if touchdown_seen and sim.airspeed < 2.0:
            stopped = true
            break

    if not touchdown_seen:
        push_error("Aircraft did not touch down within the 180-second approach scenario.")
        quit(1)
        return
    if not stopped:
        push_error("Aircraft touched down but did not stop on the runway.")
        quit(1)
        return
    if touchdown_position.z < -1710.0 or touchdown_position.z > 1710.0:
        push_error("Touchdown point was outside the runway.")
        quit(1)
        return
    if touchdown_sink > 5.0:
        push_error("Touchdown sink rate exceeded the landing envelope.")
        quit(1)
        return

    print("PASS: runway approach, touchdown envelope, rollout and braking to a stop.")
    quit(0)
