extends RefCounted
class_name FlightDynamics

# Educational 6-DOF model in SI units. Not certified aircraft data.
const G := 9.80665
const MASS := 64500.0
const WING_AREA := 122.6
const WING_SPAN := 35.8
const MEAN_CHORD := 4.2
const ASPECT_RATIO := WING_SPAN * WING_SPAN / WING_AREA
const OSWALD_EFFICIENCY := 0.82
const MAX_THRUST := 240000.0
const GEAR_HEIGHT := 2.69
const RUNWAY_HALF_WIDTH := 43.0
const RUNWAY_HALF_LENGTH := 1710.0
const STALL_ALPHA := deg_to_rad(15.0)
const TAKEOFF_SPEED := 72.0
const INERTIA := Vector3(6.7e6, 5.6e6, 5.6e6)

var position := Vector3(0.0, GEAR_HEIGHT, 1200.0)
var attitude := Quaternion.IDENTITY
var velocity := Vector3.ZERO
var angular_velocity := Vector3.ZERO
var throttle := 0.12
var engine_spool := 0.35
var flaps_degrees := 15
var gear_down := true
var brakes := false
var on_ground := true
var crashed := false
var paused := true
var assist_enabled := true
var phase := "PARKED"
var touchdown_quality := ""
var wind_world := Vector3.ZERO
var airspeed := 0.0
var indicated_airspeed := 0.0
var altitude_m := GEAR_HEIGHT
var vertical_speed_fpm := 0.0
var heading_degrees := 0.0
var pitch_degrees := 0.0
var bank_degrees := 0.0
var angle_of_attack_degrees := 0.0
var sideslip_degrees := 0.0
var load_factor := 1.0
var stall_warning := false
var lift_newtons := 0.0
var drag_newtons := 0.0
var last_sink_rate := 0.0

func reset(mode: String = "runway") -> void:
    position = Vector3(0.0, GEAR_HEIGHT, 1200.0)
    attitude = Quaternion.IDENTITY
    velocity = Vector3.ZERO
    angular_velocity = Vector3.ZERO
    throttle = 0.12
    engine_spool = 0.35
    flaps_degrees = 15
    gear_down = true
    brakes = false
    on_ground = true
    crashed = false
    paused = false
    phase = "PARKED"
    touchdown_quality = ""
    last_sink_rate = 0.0

    if mode == "air":
        position = Vector3(0.0, 950.0, 120.0)
        attitude = Quaternion(Vector3.UP, deg_to_rad(18.0)) * Quaternion(Vector3.RIGHT, deg_to_rad(3.0))
        velocity = attitude * Vector3(0.0, 0.0, -142.0)
        throttle = 0.68
        engine_spool = 1.0
        flaps_degrees = 0
        gear_down = false
        on_ground = false
        phase = "AIRBORNE"
    elif mode == "free":
        position = Vector3(0.0, 1500.0, 0.0)
        attitude = Quaternion(Vector3.UP, deg_to_rad(42.0)) * Quaternion(Vector3.RIGHT, deg_to_rad(2.0))
        velocity = attitude * Vector3(0.0, 0.0, -155.0)
        throttle = 0.55
        engine_spool = 1.0
        flaps_degrees = 0
        gear_down = false
        on_ground = false
        phase = "AIRBORNE"
    elif mode == "approach":
        position = Vector3(0.0, 330.0, -9500.0)
        attitude = Quaternion(Vector3.UP, PI) * Quaternion(Vector3.RIGHT, deg_to_rad(6.0))
        velocity = Vector3(0.0, -2.5, 70.0)
        throttle = 0.23
        engine_spool = 1.0
        flaps_degrees = 30
        gear_down = true
        on_ground = false
        phase = "APPROACH"

    _update_telemetry()

func cycle_flaps() -> void:
    var settings := [0, 10, 20, 30]
    var index := settings.find(flaps_degrees)
    flaps_degrees = settings[(index + 1) % settings.size()]

func toggle_gear() -> void:
    gear_down = not gear_down

func step(delta: float, controls: Dictionary) -> void:
    if paused or crashed:
        return

    var dt := clampf(delta, 0.0001, 0.025)
    var roll_input := clampf(float(controls.get("roll", 0.0)), -1.0, 1.0)
    var pitch_input := clampf(float(controls.get("pitch", 0.0)), -1.0, 1.0)
    var rudder_input := clampf(float(controls.get("rudder", 0.0)), -1.0, 1.0)
    var target_throttle := clampf(float(controls.get("throttle", throttle)), 0.0, 1.0)
    brakes = bool(controls.get("brake", brakes))
    assist_enabled = bool(controls.get("assist", assist_enabled))

    throttle = move_toward(throttle, target_throttle, dt * 0.72)
    engine_spool = move_toward(engine_spool, 1.0, dt * 0.22)

    var air_velocity_world := velocity - wind_world
    var body_air_velocity: Vector3 = attitude.inverse() * air_velocity_world
    var speed := body_air_velocity.length()
    airspeed = speed
    var alpha := 0.0
    var beta := 0.0
    if speed > 1.0:
        alpha = atan2(-body_air_velocity.y, -body_air_velocity.z)
        beta = asin(clampf(body_air_velocity.x / speed, -0.95, 0.95))

    var density := 1.225 * exp(-maxf(position.y, 0.0) / 8500.0)
    var dynamic_pressure := 0.5 * density * speed * speed
    var flap_fraction := float(flaps_degrees) / 30.0
    var absolute_alpha := absf(alpha)
    var cl_max := 1.58 + 0.62 * flap_fraction
    var cl := clampf(0.20 + 5.2 * alpha + 0.90 * flap_fraction, -0.78, cl_max)
    var stall_blend := clampf((absolute_alpha - STALL_ALPHA) / deg_to_rad(8.0), 0.0, 1.0)
    stall_blend = stall_blend * stall_blend * (3.0 - 2.0 * stall_blend)
    if stall_blend > 0.0:
        var post_stall_cl := signf(alpha) * maxf(0.48, cl_max - (absolute_alpha - STALL_ALPHA) * 2.0)
        cl = lerpf(cl, post_stall_cl, stall_blend)

    var cd_zero := 0.026 + 0.020 * flap_fraction + (0.020 if gear_down else 0.0)
    var induced_drag := (cl * cl) / (PI * OSWALD_EFFICIENCY * ASPECT_RATIO)
    var stall_drag := maxf(0.0, absolute_alpha - STALL_ALPHA) * 0.95
    var cd := cd_zero + induced_drag + stall_drag
    var side_coefficient := -0.78 * beta + 0.20 * rudder_input

    var lift_body := Vector3.ZERO
    var drag_body := Vector3.ZERO
    var side_force_body := Vector3.ZERO
    if speed > 0.1:
        var airflow_direction := body_air_velocity / speed
        var lift_direction := Vector3.RIGHT.cross(airflow_direction).normalized()
        lift_body = lift_direction * dynamic_pressure * WING_AREA * cl
        drag_body = -airflow_direction * dynamic_pressure * WING_AREA * cd
        side_force_body = Vector3(dynamic_pressure * WING_AREA * side_coefficient, 0.0, 0.0)

    var thrust_body := Vector3(0.0, 0.0, -MAX_THRUST * (0.045 + 0.955 * throttle) * engine_spool)
    var total_force_body := lift_body + drag_body + side_force_body + thrust_body
    var total_force_world: Vector3 = attitude * total_force_body + Vector3.DOWN * MASS * G
    var lift_world: Vector3 = attitude * lift_body
    lift_newtons = lift_body.length()
    drag_newtons = drag_body.length()

    var pitch_angle := get_pitch_radians()
    var bank_angle := get_bank_radians()
    var effective_aileron := roll_input
    var effective_elevator := pitch_input
    if assist_enabled:
        if absf(roll_input) < 0.06:
            effective_aileron = clampf(-bank_angle * 1.25 - angular_velocity.z * 0.50, -0.45, 0.45)
        if absf(pitch_input) < 0.06:
            if on_ground:
                effective_elevator = clampf(-pitch_angle * 1.1 - angular_velocity.x * 0.5, -0.25, 0.25)
            else:
                var thrust_world: Vector3 = attitude * thrust_body
                var required_lift := maxf(MASS * G - thrust_world.y, MASS * G * 0.75)
                var target_cl := required_lift / maxf(dynamic_pressure * WING_AREA * cos(alpha), 2000.0)
                var target_alpha := clampf((target_cl - 0.20 - 0.90 * flap_fraction) / 5.2, deg_to_rad(1.5), deg_to_rad(13.0))
                var trim_elevator := target_alpha * 1.125
                effective_elevator = clampf(trim_elevator + (target_alpha - alpha) * 1.8 - angular_velocity.x * 0.52, -0.35, 0.45)

    var safe_speed := maxf(speed, 22.0)
    var pitch_moment_coefficient := -0.72 * alpha + 0.64 * effective_elevator - 4.8 * angular_velocity.x * MEAN_CHORD / (2.0 * safe_speed)
    var yaw_moment_coefficient := -0.13 * beta - 0.14 * rudder_input - 0.78 * angular_velocity.y * WING_SPAN / (2.0 * safe_speed)
    var roll_moment_coefficient := -0.03 * effective_aileron - 0.08 * beta - 1.0 * angular_velocity.z * WING_SPAN / (2.0 * safe_speed)
    var moments := Vector3(
        dynamic_pressure * WING_AREA * MEAN_CHORD * pitch_moment_coefficient,
        dynamic_pressure * WING_AREA * WING_SPAN * yaw_moment_coefficient,
        dynamic_pressure * WING_AREA * WING_SPAN * roll_moment_coefficient
    )

    var angular_momentum := Vector3(
        INERTIA.x * angular_velocity.x,
        INERTIA.y * angular_velocity.y,
        INERTIA.z * angular_velocity.z
    )
    var gyroscopic_term := angular_velocity.cross(angular_momentum)
    var angular_acceleration := Vector3(
        (moments.x - gyroscopic_term.x) / INERTIA.x,
        (moments.y - gyroscopic_term.y) / INERTIA.y,
        (moments.z - gyroscopic_term.z) / INERTIA.z
    )

    velocity += (total_force_world / MASS) * dt
    position += velocity * dt
    angular_velocity += angular_acceleration * dt
    angular_velocity.x = clampf(angular_velocity.x, -1.25, 1.25)
    angular_velocity.y = clampf(angular_velocity.y, -0.85, 0.85)
    angular_velocity.z = clampf(angular_velocity.z, -1.25, 1.25)

    var angular_speed := angular_velocity.length()
    if angular_speed > 0.00001:
        var rotation_step := Quaternion(angular_velocity / angular_speed, angular_speed * dt)
        attitude = (attitude * rotation_step).normalized()

    _update_ground_contact(lift_world, speed, dt)
    _update_telemetry(alpha, beta, density, cl_max)
    _update_phase()

func _update_ground_contact(lift_world: Vector3, speed: float, dt: float) -> void:
    if on_ground:
        if lift_world.y > MASS * G * 1.02 and speed >= TAKEOFF_SPEED and throttle >= 0.65:
            on_ground = false
            phase = "LIFTOFF"
            return

        position.y = GEAR_HEIGHT
        velocity.y = 0.0
        var forward := attitude * Vector3.FORWARD
        var right := attitude * Vector3.RIGHT
        var ground_forward := Vector3(forward.x, 0.0, forward.z).normalized()
        var ground_right := Vector3(right.x, 0.0, right.z).normalized()
        var horizontal_velocity := Vector3(velocity.x, 0.0, velocity.z)
        var along_speed := horizontal_velocity.dot(ground_forward)
        var lateral_speed := horizontal_velocity.dot(ground_right)
        along_speed = move_toward(along_speed, 0.0, 0.018 * G * dt)
        if brakes:
            along_speed = move_toward(along_speed, 0.0, 5.2 * dt)
        lateral_speed = move_toward(lateral_speed, 0.0, 2.4 * dt)
        velocity.x = ground_forward.x * along_speed + ground_right.x * lateral_speed
        velocity.z = ground_forward.z * along_speed + ground_right.z * lateral_speed

        if speed > 18.0 and (absf(position.x) > RUNWAY_HALF_WIDTH or absf(position.z) > RUNWAY_HALF_LENGTH):
            crashed = true
            phase = "RUNWAY EXCURSION"
    else:
        if position.y <= GEAR_HEIGHT:
            var sink_rate := maxf(0.0, -velocity.y)
            var bank := absf(get_bank_radians())
            var pitch := get_pitch_radians()
            var on_runway := absf(position.x) <= RUNWAY_HALF_WIDTH and absf(position.z) <= RUNWAY_HALF_LENGTH
            if not gear_down:
                crashed = true
                phase = "GEAR-UP LANDING"
            elif not on_runway:
                crashed = true
                phase = "OFF-FIELD LANDING"
            elif sink_rate > 5.0 or bank > deg_to_rad(18.0) or pitch < deg_to_rad(-8.0) or pitch > deg_to_rad(18.0):
                crashed = true
                phase = "HARD LANDING"
            else:
                last_sink_rate = sink_rate
                if sink_rate < 1.6 and bank < deg_to_rad(5.0):
                    touchdown_quality = "BUTTER"
                elif sink_rate < 2.8 and bank < deg_to_rad(9.0):
                    touchdown_quality = "SOFT"
                else:
                    touchdown_quality = "FIRM"
                position.y = GEAR_HEIGHT
                velocity.y = 0.0
                angular_velocity *= 0.35
                on_ground = true
                phase = "ROLLOUT"

func _update_telemetry(alpha: float = 0.0, beta: float = 0.0, density: float = 1.225, cl_max: float = 1.8) -> void:
    var forward := attitude * Vector3.FORWARD
    var right := attitude * Vector3.RIGHT
    altitude_m = position.y
    vertical_speed_fpm = velocity.y * 196.8504
    heading_degrees = fposmod(rad_to_deg(atan2(-forward.x, -forward.z)), 360.0)
    pitch_degrees = rad_to_deg(asin(clampf(forward.y, -1.0, 1.0)))
    bank_degrees = rad_to_deg(atan2(-right.y, right.x))
    angle_of_attack_degrees = rad_to_deg(alpha)
    sideslip_degrees = rad_to_deg(beta)
    var current_speed := (velocity - wind_world).length()
    airspeed = current_speed
    indicated_airspeed = current_speed * sqrt(density / 1.225) * 1.943844
    var stall_speed := sqrt((2.0 * MASS * G) / maxf(1.225 * WING_AREA * cl_max, 1.0)) * 1.943844
    stall_warning = not on_ground and current_speed > 15.0 and (absf(alpha) > STALL_ALPHA or indicated_airspeed < stall_speed * 1.08)
    load_factor = lift_newtons / (MASS * G)

func _update_phase() -> void:
    if crashed:
        return
    if on_ground:
        if touchdown_quality != "":
            phase = "ROLLOUT - " + touchdown_quality
        elif airspeed > 36.0:
            phase = "TAKEOFF ROLL"
        elif airspeed > 2.0:
            phase = "TAXI"
        else:
            phase = "PARKED"
    elif stall_warning:
        phase = "STALL WARNING"
    elif altitude_m < 25.0:
        phase = "LOW ALTITUDE"
    else:
        phase = "AIRBORNE"

func get_pitch_radians() -> float:
    var forward := attitude * Vector3.FORWARD
    return asin(clampf(forward.y, -1.0, 1.0))

func get_bank_radians() -> float:
    var right := attitude * Vector3.RIGHT
    return atan2(-right.y, right.x)

func get_telemetry() -> Dictionary:
    return {
        "phase": phase,
        "airspeed": indicated_airspeed,
        "true_airspeed": airspeed,
        "altitude_ft": altitude_m * 3.28084,
        "vertical_speed_fpm": vertical_speed_fpm,
        "heading": heading_degrees,
        "pitch": pitch_degrees,
        "bank": bank_degrees,
        "aoa": angle_of_attack_degrees,
        "sideslip": sideslip_degrees,
        "throttle": throttle * 100.0,
        "engine": engine_spool * 100.0,
        "flaps": flaps_degrees,
        "gear_down": gear_down,
        "on_ground": on_ground,
        "stall": stall_warning,
        "load_factor": load_factor,
        "lift_kn": lift_newtons / 1000.0,
        "drag_kn": drag_newtons / 1000.0,
        "touchdown": touchdown_quality,
        "crashed": crashed
    }
