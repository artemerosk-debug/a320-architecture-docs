# SKYHAWK development test matrix

This file is intentionally conservative: source code being present is not evidence that the feature has passed a runtime test.

| Area | Current status | Evidence / next verification |
|---|---|---|
| Project layout and scene references | Implemented | Godot headless import is still pending. |
| Six-degree-of-freedom flight model | Implemented | SI-unit force, moment and inertia integration; requires Godot runtime validation. |
| Runway takeoff smoke test | Test authored | Must pass in Godot 4.8 headless CI before being marked verified. |
| Stall and post-stall lift behaviour | Implemented | Numerical model sanity check only; not yet validated against a Godot run or real aircraft data. |
| Touch joystick and throttle rail | Implemented in source | Physical smartphone input test still required. |
| Rudder, brakes, flaps and landing gear controls | Implemented in source | Input and state transitions need runtime verification. |
| Chase and cockpit camera positions | Implemented in source | Visual framing still needs inspection in a real rendered session. |
| Frame rate and thermal behaviour | Not measured | Must be profiled on a physical phone. |
| Android APK / web export | Not built | Export templates and platform export configuration still need to be added after the project passes import and smoke tests. |

## Validation labels

- Implemented: the corresponding source or resource exists.
- Automated: an automated test has executed and passed.
- Runtime inspected: the scene has been launched and visually or interactively inspected.
- Device verified: the exact behaviour has been checked on physical hardware.

The current flight model is an educational approximation. It is not certified, and it does not claim to reproduce Airbus A320 performance or handling qualities.
