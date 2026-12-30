extends SceneTree

var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var packed := load("res://scenes/main.tscn") as PackedScene
	_check(packed != null, "main scene resource loads")
	if packed == null:
		quit(1)
		return

	var instance := packed.instantiate()
	root.add_child(instance)
	await process_frame

	var aircraft := instance.get_node_or_null("SkyhawkTrainer") as SkyhawkAircraft
	_check(aircraft != null, "main scene creates the aircraft")
	if aircraft == null:
		instance.queue_free()
		quit(1)
		return

	var hud := instance.get_node("HUD").get_child(2) as SkyhawkMobileHUD
	_check(hud != null, "touch HUD is created")

	var gear_colliders: Array = aircraft.get("_gear_colliders")
	var gear_visuals: Array = aircraft.get("_gear_visuals")
	_check(gear_colliders.size() == 3, "three landing gear collision shapes exist")
	_check(gear_visuals.size() == 3, "three landing gear visuals exist")

	var deployed := true
	for collider in gear_colliders:
		deployed = deployed and not collider.disabled
	_check(deployed, "landing gear starts deployed")

	hud.gear_is_down = false
	aircraft.gear_down = false
	await physics_frame
	await physics_frame
	var retracted := true
	for collider in gear_colliders:
		retracted = retracted and collider.disabled
	var hidden := true
	for visual in gear_visuals:
		hidden = hidden and not visual.visible
	_check(retracted and hidden, "gear retraction disables collision and hides wheels")

	hud.gear_is_down = true
	aircraft.gear_down = true
	await physics_frame
	await physics_frame
	var restored := true
	for collider in gear_colliders:
		restored = restored and not collider.disabled
	var visible_again := true
	for visual in gear_visuals:
		visible_again = visible_again and visual.visible
	_check(restored and visible_again, "gear extension restores collision and wheel visuals")

	_check(aircraft.mass > 0.0 and aircraft.wing_area > 0.0, "aircraft has valid mass and wing area")

	instance.queue_free()
	if failures > 0:
		push_error("Aircraft integration tests failed: %d" % failures)
		quit(1)
	else:
		print("SKYHAWK AIRCRAFT INTEGRATION: all 9 checks passed")
		quit(0)

func _check(condition: bool, label: String) -> void:
	if condition:
		print("PASS: ", label)
	else:
		failures += 1
		push_error("FAIL: " + label)
