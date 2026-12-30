# SKYHAWK - Flight Dynamics Lab

A free, mobile-first 3D flight-simulator project built with Godot 4.8 Stable.

## What is in this development build

- Procedural twin-engine narrow-body jet geometry, built from meshes in GDScript.
- A procedural island airfield with runway markings, terminal, control tower, apron, edge lights, hills, ocean and cloud banks.
- A six-degree-of-freedom educational flight model: body-axis lift and drag, angle of attack, post-stall lift break, thrust spool, aerodynamic moments, angular inertia, wind input, ground roll and touchdown envelope.
- A native touch HUD drawn over the 3D view: pitch/roll stick, throttle rail, rudder, brakes, flaps, gear, camera and pause controls.
- Runway start, airborne and free-flight scenarios.
- Chase and cockpit camera positions.

## Touch controls

- Left on-screen stick: roll and pitch. Drag up to raise the nose; drag down to lower it.
- Right vertical rail: throttle.
- RUD left / right: rudder.
- BRAKE: hold wheel brakes.
- GEAR: retract or extend landing gear.
- FLAPS: cycle 0, 10, 20 and 30 degrees.
- VIEW: switch chase and cockpit views.
- Pause button: pause or resume the simulation.

Desktop fallback for development: A/D roll, W/S pitch, Q/E rudder, Shift/Ctrl throttle, Space brakes, F flaps, G gear, C camera.

## Runway and aircraft model

The initial aircraft is an original, A320-class twin-engine narrow-body approximation. It is not a licensed Airbus model and does not use validated A320 performance data. Its purpose is to provide a coherent and controllable flight sandbox, not an operational training device.

## Validation policy

A feature is not called tested merely because source code exists for it. The project keeps separate records for static/source checks, automated headless tests, and physical-device validation. Touch response and frame rate on a specific phone require a real device test.

## Free software policy

No paid APIs, subscriptions, hosted servers, generative credits or paid assets are used. The project code is MIT licensed. Godot Engine and any future third-party assets retain their own licenses.
