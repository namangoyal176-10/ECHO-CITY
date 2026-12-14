# Step 1F — Interactive interiors and Aster Recovery

## Interiors

Five new buildings are connected to Meridian without a loading screen. Each has two furnished rooms
on the ground floor and two upstairs. Aster adds two basement rooms, for 22 enclosed rooms across
11 interior floors. Five walkable roofs are counted separately. Eleven stair flights connect the
levels, and two lifts connect ground and upper floors in the corporate office and shopping complex.

| Building | Interior and routes |
| --- | --- |
| Palewater Apartments | Beds, sofas, personal belongings, upper rooms, rear door, outside stairs, roof |
| Helix Corporate | Desks, monitors, cabinets, call panels, moving elevator, rear door, stairs, roof |
| Aster Research | Lab benches and equipment, mission archive, basement stair, hidden service panel, rear door, roof |
| Relay Freight | Industrial machinery, crates and storage, utility terminal, rear door, stairs, roof |
| Afterlight Galleria | Display counters, broken furniture, moving elevator, rear door, stairs, roof |

The new buildings use individual wall, sill, floor and doorway colliders. Window frames have
clear openings for sightlines and colliders for glazing. The lab terrain is split to make a genuine
basement opening. Stair landing slabs join the upper floors and roofs. Lift shafts have a moving
deck and interlocked landing barriers. A lift command is accepted from inside the car or by a
call panel when the car is elsewhere. The deck carries Raven between actual floor elevations.

## Interactions and mission

- Walk toward the highlighted object and press **E**. Selection checks proximity, vertical
  separation, and line of sight. The game passes a single use intent into the action system.
- Open Meridian's map with **N**. The map shows entrances, floor, stair and lift markers, the current
  mission objective, and checkpoints. Press **I** to see inventory. **H** applies a carried medkit and
  **J** installs a carried energy cell.
- Enter **Aster Research** on the northwest side of the map. Find the card in the west ground-floor
  room. Open the restricted archive across the corridor and recover the data module.
- Return to a checkpoint and press **E** to deliver the module, receive a recovery reward, and
  restore Raven's suit. Meridian Gate is the map's return waypoint. The lab basement contains a
  concealed service panel and an optional mystery cache.
- Checkpoints, visited buildings, survey discoveries, collected items, inventory counts and
  mission progress are saved in `exploration-v1.txt` in the game's macOS Application Support
  directory. The file uses a versioned format and an atomic replace. Headless and scripted launches
  do not use this save. Lights, door poses and car position are session state.

## Architecture and audio

`interiors` defines pure mission, inventory, lift, selection and persistence data.
`interior_city` builds procedural shells and props. The existing spatial grid indexes the new
static pieces. The game caches nearby dynamic doors and lifts in 12 m neighborhoods and updates
door motors only while they move. Frustum and distance checks remain active. Detail props on
unrelated floors are culled indoors, and materials share the native rlgl batching path.

Raven uses the existing character collision sweeps, a shorter indoor camera boom and the existing
world obstruction query. A new indoor fade dampens the outdoor sound beds and brings in
ventilation as Raven crosses the shell. Metal and indoor footsteps, doors, lift motor and arrival,
collection, clearance, and terminal cues are generated from game events. Indoor step and lift
arrival recipes use short delay taps. The existing music, outdoor zone blend, master, music and
effects controls, and positional voice pool remain in use. All new geometry and synthesis are
original procedural assets under the [project and third-party notices](../THIRD_PARTY.md).

## Desktop playtest

Run the native executable in the Mac's Terminal app.

```sh
cd /Users/namangoyal/Desktop/ECHOCITY
./build/release/games/echocity/EchoCity
```

1. Open N and visit each entrance. Check the ground, upper and roof routes via the exterior
   stairs. Return through rear exits. Approach windows and walls from the inside.
2. In Helix and Afterlight, step fully into the elevator and press E. Ride up, exit, and call
   the elevator from the other landing. Verify that the closed shaft barrier blocks an empty shaft.
3. Follow Aster Recovery. Before taking the card, try the archive door. Return with the card,
   recover the module, and use a checkpoint. Close and relaunch the game to check persistence.
4. Try H and J with a depleted suit and a carried resource. Check door, terminal, lights and
   pickup sounds, indoor versus outdoor ambience, and the two elevator sounds. Compare V
   camera modes while walking a corridor or climbing stairs.

## Reproducible benchmark

The previous release executable is saved in the ignored build tree as `EchoCity-step1e`.
Compare the same smoke workload with camera and pose updates enabled on both versions.

```sh
python3 tools/benchmark_echocity.py build/release/games/echocity/EchoCity-step1e \
  build/release/games/echocity/EchoCity --headless --include-pose --frames 1200000 --runs 5
```

Drop `--include-pose` for a simulation-only comparison. Neither headless measurement is a
frame-rate result. For an on-screen benchmark, omit both headless flags, use `--frames 1200`,
and run the command in a logged-in desktop Terminal session.

## Recorded verification

The native arm64 Release build passed. All 25 CI-filtered CTest targets passed in 11.12 seconds,
and the physics benchmark passed separately. The expanded world suite passed 11 test cases and
215 assertions. It exercised every new main entrance, rear exit, upper floor and roof; both
elevator rides; the Aster basement round trip; the actual archive collision and mission order;
inventory, checkpoint recovery, save parsing, and indoor audio transitions. The 180-tick
EchoCity smoke test reported 66 interaction points. The original 2D platformer reproduced state
hash `384cc663100828b0`.

| Median for 1.2 million headless steps, five interleaved trials | Step 1E | Step 1F |
| --- | ---: | ---: |
| Pose and camera calculations enabled | 1.038 s | 1.039 s |
| Simulation-only headless | 0.311 s | 0.316 s |

The native executable and both upstream GPU-labeled tests timed out during Cocoa window startup
in automation. Audio playback, interactive visuals, and graphical FPS still require a desktop
playtest. The [Step 1E hosted CI](https://github.com/namangoyal176-10/ECHO-CITY/actions/runs/49351354583)
was canceled before any steps because GitHub could not acquire a macOS ARM runner. The CI test
filter and runner configuration remain in place.

## Limits

The rooms are authored prototype layouts, clear windows use framed openings with collision, and
lifts have two stops. Audio uses stereo positioning and synthesized delay taps. It does not model
room propagation or architectural acoustic occlusion. Inventory has consumables and mission items.
Step 2 remains subject to review.
