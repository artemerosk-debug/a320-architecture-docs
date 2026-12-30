# SKYHAWK — Mobile Flight Simulator

A free, open-source mobile-first flight simulator prototype built with Godot Engine 4.8.

## Current development slice

- 3D aircraft with rigid-body dynamics.
- Simplified aerodynamic lift, induced/profile drag, thrust and angle-of-attack stall degradation.
- Three-axis control inputs.
- Touch-first on-screen flight stick and throttle.
- Basic runway, ground, sky and sun.
- Chase and cockpit camera foundations.
- HUD with indicated airspeed, altitude, vertical speed and heading.

## Engine

Godot 4.8 stable, GDScript, GL Compatibility renderer.

## Controls

Touch:
- Left lower area: pitch and roll flight stick.
- Right vertical slider: throttle.
- Top-right buttons: camera, landing gear, flaps, brakes, pause.

Desktop development fallback:
- Arrow keys: pitch and roll.
- A / D: yaw.
- W / S: throttle.
- C: camera.
- Escape: pause.

## Important status

This is the initial vertical-slice foundation, not a finished simulator. Godot 4.8 headless project import and scene startup have passed in GitHub Actions. The aerodynamic model and ground interaction still require iterative calibration. Physical Android touch behavior and performance have not yet been tested on a device.

## License

Project source: MIT. Godot Engine is distributed under the MIT license. Third-party assets are not included in this initial slice.
