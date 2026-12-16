# Phase 1 — Dead Channel

## Showcase and controls

Follow the teal Exchange sign, read the console, find the relay cell behind cargo in the West Store, and then leave by either shutter. Wait for the Watcher's warning or use the truck and alley as cover. Disrupt the Watcher with a pulse, then deliver the cell to the street uplink. The reward increases pulse capacity to four. The uplink can replenish an empty pulse reserve.

| Control | Action |
| --- | --- |
| WASD | Camera-relative movement |
| Option / Alt | Walk |
| Shift | Sprint |
| Space | Jump |
| C | Crouch |
| Mouse | Orbit |
| E | Interact |
| Q | Pulse |
| F2 | Settings |
| Escape | Release mouse or close settings |

The Android preset uses `com.namangoyal.echocity.evaluation`. Left drag moves, right drag looks, and the action row uses Godot's multitouch buttons. Settings expose mouse/touch sensitivity and independent Music, Ambience, and Effects volumes. Saved mission milestones and settings use a separate `phase-one.cfg` in the Godot user-data folder. The smoke writes its test save to a temporary file.

## Architecture

- `exchange.gd` wires the showcase scene, smoke route and service modules.
- `characters/`, `animations/` and `input/` own Raven's movement, camera, finish, and input. The skeletal gait player blends existing walk and run clips. Sprint varies the playback rate. Source samples provide an airborne pose, a crouch stance, and a subtle idle loop. The crouch changes capsule height and checks overhead clearance before standing.
- `environments/` builds the street and its two-room exchange from reusable modules and simpler collision pieces. Both door panels move their collision with the visible geometry. The 3D environment owns color grading, fog, lighting and quality tiers. High enables local shadows and a reflection probe. Balanced uses directional shadows and selective glow where supported. Low reduces shadow, antialiasing and post-processing cost.
- `enemies/`, `weapons/` and `abilities/` implement the Watcher's sight-driven patrol, pursuit, telegraph, hit and disruption states alongside the line-of-sight pulse. The Watcher reuses the licensed animated shell with a revised metal finish and a state-driven optic and light.
- `missions/`, `inventory/` and `save/` contain milestone rules, pulse resources and save IO. `ui/` and `audio/` mix and present them.
- `assets/Prototype-LICENSE.txt` contains the art and audio provenance. The finished Raven keeps the existing modeled helmet, armor plates, gloves, boots and backpack with a charcoal PBR finish, cyan trim and geometry-derived visor mask. The base character is the licensed Grab3D rig, credited with its AI-assisted origin. The visor and adjusted maps are reproducible using `tools/author_raven_finish.py`.

## Native C++ reuse

The existing native `echocity_sim` target contains combat, operations, exploration, journal and progression rules alongside functions tied to Lambda's math and collision types. The next boundary worth testing is an engine-independent rules library exposing mission snapshots, inventory deltas and combat results with plain data. Keep input, scene collision, animation, rendering, and save location in Godot. Reuse native tests against the C++ rules, add a narrow `godot-cpp` binding, and test both arm64 macOS and Android builds if the broader game outgrows the GDScript rules.

This showcase uses small GDScript rules because they have no measurable bottleneck in the headless run and are easier to iterate and export in a single slice. The report evaluates the bridge; the build has no GDExtension dependency. [Godot GDExtension workflow](https://docs.godotengine.org/en/4.7/tutorials/scripting/cpp/gdextension_cpp_example.html)

## Evidence and remaining work

- The headless scene runs the real controller, character rig and imported material. The smoke checks source gaits, jump and crouch, camera setup, both shutters, pursuit warning and damage, a pulse, the hidden cell, mission completion, seven audio resources, and a temporary save round trip. It cannot validate GPU appearance or sound playback.
- Graphical launch was attempted with Metal and OpenGL on this host. Both aborted before capture. The previously reported 60 FPS came from the user's evaluation prototype, before this update. There is no measured Phase 1 GPU frame time or physical Android gameplay result.
- The launch command supports `-- --review-capture` to collect a street and lobby image from a working macOS desktop session. `--rendering-method gl_compatibility` is a fallback. It has a different rendering feature set. [Godot renderer support](https://docs.godotengine.org/en/stable/tutorials/rendering/renderers.html)
- Raven still needs bespoke jump, climb-free locomotion transitions, crouch gait and idle performance captures before final art approval. Review armor highlights and visor legibility in motion. The Watcher is a single showcase opponent without area navigation or squad tactics. Quality and multitouch require real-device review.

| Verification | Actual result |
| --- | --- |
| Godot 4.7 import and run | Passed. The route completed in 707 physics ticks, crossed both shutters, took damage, fired a pulse, delivered the cell, and earned four-cell capacity. The HUD/audio flow dispatched 43 cue events. Temporary save replacement and reload passed. |
| Android | Version 0.2.0, code 2. The arm64 debug export, APK signature verification, and 16 KiB APK zip alignment passed. The package ID remains `com.namangoyal.echocity.evaluation`. No physical-device run. |

### Headless performance

Measured six alternating runs after one warm-up per build, each at 1,800 fixed ticks on the same Mac, including startup and scene setup. Each build ran its own traversal and gameplay route. The workloads differ, and neither run rendered frames or sent audible output.

| Godot build | Median CPU time | Median peak RSS |
| --- | ---: | ---: |
| Evaluation baseline | 1.103 s | 253.2 MiB |
| Phase 1 | 1.253 s | 295.5 MiB |

The measured cost increased by 0.150 s CPU and 42.3 MiB RSS. The new prop variants share the existing truck atlas. High quality is optional. GPU load, real frame pacing, and thermals still need the same camera path on macOS and the target Android phone.
