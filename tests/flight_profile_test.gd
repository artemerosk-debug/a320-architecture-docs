extends SceneTree

const FlightDynamics = preload("res://scripts/flight_dynamics.gd")

func _initialize() -> void:
    var sim: FlightDynamics = FlightDynamics.new()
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
    for step_index in range(120 * 60):
        if sim.airspeed > 48.0:
            controls["pitch"] = 0.14
        sim.step(1.0 / 120.0, controls)
        if sim.crashed:
            push_error("Crash during takeoff: " + sim.phase)
            quit(1)
            return
        if not sim.on_ground:
            takeoff_seen = true
            break

    if not takeoff_seen:
        push_error("No liftoff in 60 seconds.")
        quit(1)
        return

    print("PROFILE: liftoff IAS %.1f kt / AoA %.1f deg / lift %.1f kN" % [
        sim.indicated_airspeed,
        sim.angle_of_attack_degrees,
        sim.lift_newtons / 1000.0
    ])

    controls["pitch"] = 0.08
    var minimum_altitude: float = sim.position.y
    var maximum_altitude: float = sim.position.y
    var minimum_ias: float = sim.indicated_airspeed
    var maximum_ias: float = sim.indicated_airspeed
    for second in range(1, 21):
        if second == 5:
            controls["pitch"] = 0.0
        for step_index in range(120):
            sim.step(1.0 / 120.0, controls)
            if sim.crashed:
                push_error("Aircraft crashed in the first 20 seconds of flight: " + sim.phase)
                quit(1)
                return
        minimum_altitude = minf(minimum_altitude, sim.position.y)
        maximum_altitude = maxf(maximum_altitude, sim.position.y)
        minimum_ias = minf(minimum_ias, sim.indicated_airspeed)
        maximum_ias = maxf(maximum_ias, sim.indicated_airspeed)
        print("T+%02d IAS %.1f kt ALT %.1f m VS %.1f m/s P %.1f B %.1f AoA %.1f Lift %.1f kN Phase %s" % [
            second,
            sim.indicated_airspeed,
            sim.position.y,
            sim.velocity.y,
            sim.pitch_degrees,
            sim.bank_degrees,
            sim.angle_of_attack_degrees,
            sim.lift_newtons / 1000.0,
            sim.phase
        ])

    if sim.on_ground:
        push_error("Aircraft returned to the runway during the first 20 seconds after takeoff.")
        quit(1)
        return
    print("PROFILE SUMMARY: altitude %.1f..%.1f m, IAS %.1f..%.1f kt" % [
        minimum_altitude, maximum_altitude, minimum_ias, maximum_ias
    ])
    if sim.position.y < 15.0:
        push_error("Aircraft failed to establish a sustained initial climb after takeoff.")
        quit(1)
        return
    if sim.stall_warning:
        push_error("Aircraft remained in stall warning after the initial climb.")
        quit(1)
        return
    if sim.indicated_airspeed < 135.0 or sim.vertical_speed_fpm > 3000.0:
        push_error("Aircraft lost excessive airspeed or climbed too steeply during the initial climb.")
        quit(1)
        return

    print("PASS: sustained climb for 20 seconds, altitude %.1f m, IAS %.1f kt." % [
        sim.position.y,
        sim.indicated_airspeed
    ])
    quit(0)
