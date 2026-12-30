# SKYHAWK — Free 3D Flight Training Game

SKYHAWK is a free, mobile-first 3D flight training game. The browser build is a self-contained HTML page that uses the pinned Three.js 0.188.0 module from jsDelivr. No login, installation, paid API, account or game server is required.

## Browser game

- Entry point: `SKYHAWK_WEB/index.html`
- Rendering: WebGL 2 through Three.js 0.188.0 (MIT).
- Input: touch controls on phones and keyboard on desktop.
- Modes: guided five-gate circuit and free flight.
- Flight loop: takeoff, climb, waypoint navigation, approach and runway landing.
- Flight information: indicated airspeed, altitude, vertical speed, heading and stall warning.
- Aircraft systems: throttle, flaps, retractable landing gear, brakes and three camera views.

The game is designed for landscape orientation on phones. A modern browser with WebGL 2 and an internet connection is required to load the pinned Three.js module.

## Mobile controls

- Left virtual stick: pitch and roll.
- Right vertical slider: throttle.
- Bottom-center slider: rudder.
- Top buttons: camera, landing gear, flaps, brakes and pause.

Desktop controls: arrow keys for pitch/roll, A/D for rudder, W/S for throttle, C for camera, G for gear, F for flaps, B for brakes and Escape for pause.

## Native engine project

`SKYHAWK/` contains the separate Godot 4.8 project and the early rigid-body flight-model prototype. It is retained as a native-engine development track; it is not the browser game launcher.

## Automated checks

GitHub Actions runs:
- Godot 4.8 project import and headless startup.
- Aerodynamic unit tests.
- Aircraft/landing-gear integration tests.
- Chromium WebGL startup, throttle acceleration, control-system and mobile-viewport smoke tests.
- A second browser test against the public static CDN URL.

## Important limits

The aerodynamic model is a game-oriented approximation, not a certified flight dynamics model. Physical Android-device performance and touchscreen ergonomics still require real-device evaluation. The project is source-available under MIT; the separately licensed Three.js library is used under its MIT license.
