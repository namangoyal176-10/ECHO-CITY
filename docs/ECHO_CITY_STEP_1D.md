# Step 1D — Meridian district

Step 1D extends the native C++20 prototype on the existing LambdaEngine2D ECS, fixed-step loop, and pinned raylib backend.

## Implemented

| Area | Changes |
| --- | --- |
| District | Fifteen towers in three architectural styles have glass, annexes, doors, canopy entrances, and machinery or tapered structures on their roofs. Intersecting roads, paved alleys, service routes, abandoned vehicles, benches, barriers, crates, road debris, and layered sector signs break up the block. |
| Raven | A 32-part low-poly suit has black armor, cyan panels and visor, articulated arms and legs, shoulder plates, gloves, boots, and a backpack. Pose generation follows movement speed, distance travelled, airtime, crouch, and landing rather than animation keybinds. |
| Presentation | Procedural asphalt and facade textures replace most individual window geometry. Ambient and directional light, world-aligned stars and a crescent, distance fog, emissive accents, and depth-tested contact decals form the night palette. |
| Motion | Fixed 60 Hz acceleration and braking feed the existing axis sweeps. A brief jump buffer accepts a press just before touchdown. Crouch respects clearance. The third-person orbit damps rotation and smoothly extends after a blockage, while shortening immediately when blocked. |
| HUD | Health falls on hard landings. A defeated or out-of-bounds Raven returns to the checkpoint with restored suit state. Energy powers sprint, recovers after rest, and gates sprint once exhausted. The HUD shows FPS, view mode and a first-person crosshair. |
| Menus | Escape opens the pause menu and releases the mouse. Click Resume or Quit, or use the arrow keys and Enter. F2 switches quality, M toggles sound, and - or = changes mouse sensitivity. Quit closes the native executable. |
| Audio | Footsteps follow actual ground distance. Takeoff and landing events trigger synthesized effects. The background stream combines filtered wind noise and low oscillators. It plays quieter while paused. |

The game owns desktop controls, district data, interface and audio. `echocity_sim` holds the renderer-free operator rules. `lam_three` keeps character sweeps and camera math reusable. `lam_three_rl` owns the textures, sky drawing, frustum checks and decal pass. Static meshes share geometry handles, facade windows use small repeating images, and Low mode reduces fog distance and skips optional decoration, shadows and some stars. Original game assets and synthesized sounds are covered by the repository license. See the [asset source and third-party notes](../THIRD_PARTY.md).

## Desktop verification

Use Terminal from the logged-in macOS desktop.

```sh
cd /Users/namangoyal/Desktop/ECHOCITY
./build/release/games/echocity/EchoCity
```

1. Orbit Raven and look up to confirm that the sky, lighting, visor, backpack, and shoulder plates are visible. Explore the avenue and its alleys. Look for different rooflines, entrances, vehicles and signage.
2. Walk, sprint until energy is low, release Shift and watch regeneration. Jump, crouch and try passing under the low beam farther along the avenue. Check the character and camera against crates and walls. For the health meter, try jumping down from an elevated prop and watch for hard-landing damage.
3. Press V twice and verify both camera views. Approach a wall with the shoulder camera behind you and look for a gradual return as you move away. Test first-person crosshair and F1 statistics.
4. Listen for different walking, jumping, landing and wind sounds. Toggle M. Press Escape and verify both Resume and Quit from their buttons. Use F2 and compare submitted geometry in F1. Mouse sensitivity can be set using - and =. These controls reset between sessions.

Run the headless smoke and local regression suite from the repository root.

```sh
ctest --preset release -LE 'gpu|bench' --output-on-failure
ctest --preset release -L bench --output-on-failure
./build/release/games/echocity/EchoCity --headless --smoke --frames 180
```

## Performance comparison

Preserve the Step 1C executable before rebuilding, or build commit `1894661` into a separate build tree if no baseline executable remains. During Step 1D development the Step 1C binary was saved as `build/release/games/echocity/EchoCity-step1c` in the existing checkout.

In a desktop Terminal session, use the same window size and display for both runs. The script disables VSync and sound, warms up both executables, alternates run order and reports median wall-clock throughput including launch. The route moves, collides, jumps and changes camera during its first 180 ticks. It holds a resting crouch after that, so the benchmark covers repeated rendering from a mostly stationary view.

```sh
python3 tools/benchmark_echocity.py build/release/games/echocity/EchoCity-step1c \
  build/release/games/echocity/EchoCity --frames 1200 --runs 5
```

Use `--headless --frames 1200000` to measure CPU-side app, simulation and pose updates without opening a graphical window. Headless throughput and the count of scene meshes do not measure graphical FPS.

## Recorded verification

The full arm64 macOS release build passed. CTest passed 24/24 targets with the upstream filter, and
the physics benchmark passed separately. The Step 1D gameplay suite passed 5 cases and 30 assertions
covering acceleration and collision, sprint exhaustion and recovery, jump buffering, fall damage and
checkpoint reset, and third-person camera obstruction and recovery. The 180-tick headless game
smoke passed, and the original platformer reproduced its Step 1C state hash `384cc663100828b0`.

| Metric | Step 1C | Step 1D |
| --- | ---: | ---: |
| Headless scene meshes | 1,931 | 657 |
| Median time for 1.2 million fixed headless steps | 0.597 s | 1.286 s |
| Median launch-inclusive headless throughput | 2,011,201 steps/s | 933,367 steps/s |
| Graphical FPS | Approximately 119, previously observed by the project owner | Pending desktop measurement |

The timing comparison used five alternating runs per build on the same Mac. Step 1D reduces scene
mesh count and performs more CPU-side work in the headless path. Both executable versions stalled
in GLFW before initializing a window in the automated session. Both GPU-labeled upstream tests
reproduced the same startup stall. Visual quality, live input, desktop FPS and audible output still
need confirmation in a logged-in desktop session.

GitHub canceled the Step 1C job before any workflow steps ran because an Apple-silicon runner was not
acquired. [Step 1C workflow](https://github.com/namangoyal176-10/ECHO-CITY/actions/runs/49303886221)

## Limits

The shoulder camera and player use static boxes for collision. The cloth, armor and limbs use a procedural pose rig. Contact shadows use a ground decal pass, and emissive accents contribute appearance without lighting adjacent objects. Environments and signage are procedural and local to the district. The settings are session-only. Android builds, multiplayer, campaign progression, advanced combat and complete enemy AI remain outside this milestone.
