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
    print("APPROACH START: pos %s vel %s pitch %.1f AoA %.1f IAS %.1f" % [
        sim.position, sim.velocity, sim.pitch_degrees, sim.angle_of_attack_degrees, sim.indicated_airspeed
    ])
    for second in range(1, 181):
        for step_index in range(120):
            sim.step(1.0 / 120.0, controls)
            if sim.crashed:
                break
        if second % 10 == 0 or sim.crashed or sim.on_ground:
            print("T+%03d pos %s vel %s pitch %.1f bank %.1f AoA %.1f IAS %.1f lift %.1f phase %s" % [
                second, sim.position, sim.velocity, sim.pitch_degrees, sim.bank_degrees,
                sim.angle_of_attack_degrees, sim.indicated_airspeed, sim.lift_newtons / 1000.0, sim.phase
            ])
        if sim.crashed or sim.on_ground:
            break
    quit(0)
