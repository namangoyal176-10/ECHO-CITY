# ECHO CITY: The Silent Apocalypse

[![CI](https://github.com/namangoyal176-10/ECHO-CITY/actions/workflows/ci.yml/badge.svg)](https://github.com/namangoyal176-10/ECHO-CITY/actions)

ECHO CITY is a native C++20 3D prototype built on the LambdaEngine2D app loop, ECS, and raylib 6.0.
Explore an expanded Meridian as Raven, from the downtown towers to the Rainline Metro,
Relay Works, Glass Exchange, and the Skydeck. Discover five landmarks to complete the survey.
There are eight outdoor and metro discoveries, including concealed spaces. Step 1F also opens
five interiors and adds the Aster Recovery mission, room interactions, and persistent exploration.
Step 1G adds robotic patrols and Silent Infiltration at Relay Freight. Step 1H adds Echo Vision,
an energy-powered sonar scan, and The Forgotten Signal beneath Rainline.
Step 3 connects central Meridian to eight streamed districts. Follow the roads into the
new hospital, market, residential, research, industrial and security sites, or descend
into South Rainline and explore Memorial Plaza. See the [Step 3 city guide](docs/ECHO_CITY_STEP_3.md).
Step 3F adds Blackout Relay, a low-light exploration route from Meridian Gate through Rainline.
Read the **EVAC DISPATCH** panel west of the spawn to start, or select Blackout Relay from
the mission journal. The [Step 3F guide](docs/ECHO_CITY_STEP_3F.md) covers the route, rendering,
and current verification.
Step 4 adds Raven’s original skinned GLB, 18 animation clips, and a saved suit
wardrobe. Open it with **F3** on macOS or **Pause → Raven Kit** on Android.
See the [Step 4 character guide](docs/ECHO_CITY_STEP_4.md).

Step 5 adds **Above the Silence**, a rooftop mission in Signal Heights. Use the
amber maintenance ladder, cross the gantries, and solve the relay circuit to
disable its camera, power the lift, and find the concealed NEXUS archive.
The suit menu lets Raven spend mission credits on an energy shield and Echo Vision
upgrades. See the [Step 5 play and verification guide](docs/ECHO_CITY_STEP_5.md).

Step 6 adds **The Machine Hunt**, a weapon-free mission in Signal Heights. Restore
the dispatch terminal, slip past the Stalker, scan the concealed archive, and
bring the patrol ledger to a checkpoint after losing pursuit. Sentinels share
alerts, Watchers inspect rooftops, and Hunters telegraph energy strikes.
See the [Step 6 play and AI guide](docs/ECHO_CITY_STEP_6.md).

Step 7 adds the ECHO-X1 pulse rifle, INFERNO plasma blaster and THUNDER EMP
cannon. Recover the rifle in **Operation Blackout**, visit the armory to equip
and upgrade weapons, or try all three in the isolated combat range.
See the [Step 7 combat and play guide](docs/ECHO_CITY_STEP_7.md).

Step 7F reworks the Meridian Gate street and Helix lobby, and adds Raven and
robot models with CC0 source assets. The [showcase guide](docs/ECHO_CITY_STEP_7F.md)
includes direct-start commands, the art direction and verification notes.

See the [Helix repair and engine evaluation](docs/ECHO_CITY_ENGINE_EVALUATION.md)
for exit and checkpoint testing, renderer findings and the separate Godot comparison.

## Launch ECHO CITY on macOS

Run these commands from the repository root in the macOS Terminal app.

```sh
cmake --preset release
cmake --build --preset release --parallel 2
./build/release/games/echocity/EchoCity
```

| Control | Action |
| --- | --- |
| W, A, S, D | Move relative to the current view |
| Mouse | Look around or orbit |
| Space | Jump, try an aerial ledge grab, or pull up from a hang |
| Shift (hold) | Sprint |
| C (hold) | Crouch, brace before landing, or release a ladder or ledge |
| V | Switch first-person and third-person views |
| F1 | Toggle debug diagnostics, render counts, and world axes |
| F2 | Cycle Low, Medium, and High graphics |
| F3 | Open Raven’s wardrobe and rotating character preview |
| E | Use the highlighted action, climb a ladder, vault an obstacle, or grab and climb a ledge |
| Ctrl | Dodge in the movement direction or forward while stationary |
| X | Slide while sprinting |
| G | Activate the energy shield after unlocking it |
| P, then 1–6 | Open the suit menu and unlock, equip, or upgrade an ability |
| 1–4 during a circuit | Repeat the relay’s symbols in order |
| I | Show or hide inventory |
| H, J | Use a carried medkit or energy cell |
| N | Expand or collapse the navigation map |
| L, then Up / Down | Open the mission journal and choose the tracked objective |
| T | Cycle clear weather, light rain, heavy rain, and fog |
| Left / right mouse button | Fire / hold to aim |
| R | Reload the drawn weapon |
| 1–3 or mouse wheel | Equip or cycle available weapons |
| Tab | Holster or draw the selected weapon |
| B | Open the armory |
| F4 | Enter combat training or return to the campaign |
| M | Toggle audio |
| Alt+1, Alt+2, Alt+3, then [ or ] | Select Master, Music, or Effects and adjust volume |
| - and = | Adjust mouse sensitivity |
| Escape | Close the active menu or circuit, or toggle pause and mouse capture |
| Click or use Up/Down and Enter while paused | Choose Resume or Quit to desktop |

Start with `--low` or `--high` to choose a graphics preset, `--rain`, `--storm` or `--fog` for weather,
or `--mute` to skip audio device initialization. Volume and graphics changes last for the session.
Hard falls and robot strikes deplete health. Discovered checkpoints determine where Raven returns.
Walk or crouch to reduce noise, use solid cover to break sight, and watch the detection meter.
Press **Q** to scan a 25-unit radius for robots, equipment, controls, hidden routes and objectives.
Echo Vision spends 20% suit energy, holds highlights for five seconds after the sweep and has a
10-second cooldown. Scanning can give nearby robots a location to investigate.
Suit upgrades add 9 units of range, lower activation cost by 5 energy, or extend
highlights by 3 seconds.
Use `--yard-drill` to start south of Relay Freight or `--signal-drill` to begin inside Rainline
without loading or changing saved progress. Run with `--relay-drill` to start at
the Signal Heights dispatch with a separate temporary session. Run with
`--machine-drill` to start at the Machine Hunt safehouse with temporary progress. Use `--combat-training` for the isolated firing range
or `--blackout-drill` to start at Watchline with temporary progress.

The [Step 1H guide](docs/ECHO_CITY_STEP_1H.md) covers Echo Vision, The Forgotten Signal and manual testing.
The [Step 1G guide](docs/ECHO_CITY_STEP_1G.md) covers patrols, stealth, Silent Infiltration and benchmarks.
The [Step 1F guide](docs/ECHO_CITY_STEP_1F.md) covers interiors, Aster Recovery and persistence.
The [Step 1E guide](docs/ECHO_CITY_STEP_1E.md) covers the wider world.
See the [3D foundation](docs/ECHO_CITY_3D.md) for the engine and the [roadmap](docs/ROADMAP.md) for future milestones.

## Android arm64

Combat controls appear after a weapon unlock. Tap **Aim** to toggle, hold **Fire**,
and tap **Reload** or **Switch**. **Kit → Armory** shows weapon statistics and upgrades.

The Android app uses the same C++ game and raylib renderer as macOS. It runs in landscape
with a movement stick, camera swipe, touch actions and a mobile pause screen. The default
graphics preset is Low with a 30 FPS cap. Adjust quality, brightness, range, resolution, 30/60 FPS, weather, controls and audio from Pause.
Tap the equipped ability beside **Run** to use it. Open **Kit → Suit Upgrades** to unlock,
equip, or upgrade an ability. Use **Use** for ladders, vaults and terminals, and tap
the four symbol buttons during circuits.
Open **Mission Log** from Pause to track an objective. Open **Controls** for the touch tutorial or use **Restart checkpoint** if Raven gets stuck.

With the SDK packages installed, build both packages from the repository root.

```sh
./android/gradlew -p android :app:assembleDebug :app:bundleRelease
adb install -r android/app/build/outputs/apk/debug/app-debug.apk
adb shell am start -n com.namangoyal.echocity/.EchoActivity
```

See the [Android guide](docs/ECHO_CITY_ANDROID.md) and [Step 2C report](docs/ECHO_CITY_STEP_2C.md) for SDK versions, touch controls, validation
results and future bundle signing.

Step 2E keeps the existing mobile controls and adds a camera settings page, an optional
interactive tutorial, and a debug practice range that leaves campaign saves alone.
See the [Step 2E verification report](docs/ECHO_CITY_STEP_2E.md) for APK update instructions,
the practice launch command, and the OPPO acceptance checklist.

## Upstream LambdaEngine2D

LambdaEngine2D is a 2D engine for pixel-art games, written in C++20 on [raylib](https://www.raylib.com) 6.0. Game
state lives in an ECS world; game code is plain functions (systems) run in fixed stages of a
fixed-timestep loop. The simulation is deterministic: same binary, seed and input give the same
state hash, so games can record and replay input, run bots headless and check saves bit for bit.
raylib is confined to a few backend files; the rest is plain C++ and runs in tests without a window.

| | | |
|---|---|---|
| ![Platformer](docs/screenshots/platformer.png) | ![Shooter](docs/screenshots/shooter.png) | ![Roguelike](docs/screenshots/roguelike.png) |
| ![Pathar](docs/screenshots/pathar.png) | ![Lantern Run](docs/screenshots/lantern_run.png) | ![Tetris](docs/screenshots/tetris.png) |
| ![Invaders](docs/screenshots/invaders.png) | ![Asteroids](docs/screenshots/asteroids.png) | ![Missile Command](docs/screenshots/missile.png) |

## Start here

1. Build and run an example (see [Building](#building) below).
2. Read [docs/RECIPES.md](docs/RECIPES.md): a minimal game, common recipes and common mistakes.
3. Copy a template from `templates/` (or the closest game in `examples/`) and rename it.
4. Look up exact signatures in [docs/API_REFERENCE.md](docs/API_REFERENCE.md).

## Modules

| Module | What it has |
|---|---|
| math | `Vec2`, `Rect`, `Color`, shape tests, PCG32 streams, deterministic trig, easing, `Grid<T>` |
| core | `Result` errors, logging, string ids, `FixedString`, strict JSON, atomic writes, settings, profiler, debug overlay |
| ecs | generational entities, sparse-set pools, views, deferred commands, reflection, JSON prefabs, snapshots and undo, state hashing, hierarchy, turn scheduler |
| app | the `App` with twelve stages, plugins, multiple worlds, launch options (`--headless`, `--replay`, ...) |
| assets | typed `AssetServer` with scopes, dependencies, a worker thread and hot reload |
| three | transforms, triangle meshes, perspective camera rigs, and swept character collision |
| render | sprites, y-sorting, cameras, pixel-perfect virtual screen, sort-keyed batching, atlases, text, shaders, 2D lights |
| physics | tile collision (slopes, one-way, ladders), colliders, rigid bodies, projectiles, platformer and top-down motors, queries, steering |
| input | named actions with saved bindings, latched per-tick input, key repeat, intents, record/replay, bot drivers |
| audio | sound banks with variants, streamed music, buses, crossfades, ducking, spatial mixing |
| scene | scene stack with fades, one world per scene, versioned saves and slots |
| tilemap | Tiled and native maps, autotiling, A*, Dijkstra maps, flow fields, FOV, grid movement, procgen |
| animation | Aseprite sheets, tick-exact animators, animation graphs, tweens |
| particles | pooled emitters, bursts from simulation code, weather presets |
| ui | retained widget tree, focus navigation, themes, toasts, message log, dialogue, stock menus |

## Examples

- [`examples/basics`](examples/basics): one small program per module, in learning order, from
  `01_skeleton` (the minimal game in [docs/RECIPES.md](docs/RECIPES.md)) to `14_scene`.
- [`examples/arcade`](examples/arcade/README.md): ten small games drawn with shapes (Invaders,
  Tetris, Frogger, 2048, ...), numbered by size, largest first.
- [`examples/games`](examples/games): seven bigger games, numbered by size, largest first:
  [Pathar](examples/games/01_pathar) (grid puzzle), [Roguelike](examples/games/02_roguelike),
  [Lantern Run](examples/games/03_lantern_run) (top-down chase),
  [Shooter](examples/games/04_shooter) (arena survival),
  [Apple Trail](examples/games/05_apple_trail) (snake), [Hop Hill](examples/games/06_platformer)
  (platformer) and [Breakout](examples/games/07_breakout).

Every game takes `--bot` (autoplay) and `--headless --bot --frames N`, which runs without a window
and prints a summary line ending in the final state hash. Starter projects for four genres are in
[`templates/`](templates).

## Building

You need a C++20 compiler (Apple clang, clang or GCC), CMake 3.28+ and Ninja. On macOS:
`xcode-select --install && brew install cmake ninja`.

Platforms: tested on macOS (Apple silicon). Linux is untested and Windows is not supported yet.

```bash
cmake --preset release
cmake --build --preset release
ctest --preset release -LE "gpu|bench"
build/release/examples/games/06_platformer/platformer
build/release/examples/games/06_platformer/platformer --headless --bot --frames 3000
```

Presets: `debug`, `release`, `relwithdebinfo`, `asan`, `ci` (warnings as errors) and `bench`, each
building into `build/<preset>/`. The first configure downloads raylib, nlohmann/json and doctest
and checks each archive's SHA-256. To build offline, put the same archives in a folder:

```bash
cmake --preset release -DLAM_DEPS_DIR=/path/to/deps
```

To use the engine in your own project, `add_subdirectory` it (or FetchContent) and create the game
with `lam_add_game`. The templates show the full setup.

## Performance

Release build, Apple M1:

| Benchmark | Result |
|---|---|
| 10k sprites (render bench) | ~0.9 ms per frame |
| 50k sprites | ~3.6 ms per frame, at most 7 draw calls |
| 10k physics bodies | ~1.1 ms per tick |
| 100k-entity ECS view | ~0.15 ms |
| A* on a 64x64 grid | under 0.1 ms, no allocation |

Steady-state ticks and frames don't allocate (each module's tests check this). Benchmarks build
with the `bench` preset (ctest label `bench`).

## Layout

```
cmake/            dependency pins and build helpers (lam_add_module, lam_add_game, ...)
src/<module>/     one static library per module; public headers in include/lam/<module>/
src/core/app/     the App, stages, plugins and worlds
tests/<module>/   one doctest executable per module
examples/         basics/ (module demos), arcade/ (small games), games/ (bigger games)
templates/        starter games to copy (platformer, top-down shooter, grid puzzle, roguelike)
tools/            gen_api_reference.py
docs/             guides and the API reference
```

## Documentation

- [docs/GUIDE.md](docs/GUIDE.md): how a frame runs, worlds and scenes, events, determinism rules.
- [docs/RECIPES.md](docs/RECIPES.md): a game skeleton, recipes for common tasks, common mistakes.
- [docs/API_REFERENCE.md](docs/API_REFERENCE.md): every public declaration, generated from the headers.
- `src/<module>/README.md`: usage, file formats and systems of each module.
- `templates/<genre>/README.md`: copying, building and growing a starter game.

## License

MIT, see [LICENSE](LICENSE). Third-party libraries are downloaded at configure time and keep
their own licences (raylib: zlib/libpng; nlohmann/json and doctest: MIT). See
[THIRD_PARTY.md](THIRD_PARTY.md).
