# Step 1E — Expanded Meridian and environmental audio

## World and exploration

The playable surface boundary expanded from 81 × 86 m (6,966 m²) to 162 × 172 m (27,864 m²).
That is four times the original horizontal footprint, measured at the inner walls. It includes
buildings and other obstacles within the boundary. Underground and rooftop floor surfaces add
vertical space outside that calculation.

The original downtown connects to these areas in the same native level.

| Area | Landmarks and features |
| --- | --- |
| Signal Heights | A broad northbound boulevard, varied tower rooflines, distant silhouettes and a lit signal spire |
| Glass Quarter | A street-level exchange with a walkable hall, a second accessible rooftop and a concealed maintenance vault |
| Relay Works | Warehouse roofs, industrial yards, machinery, broken lights, parked vehicles and a loading ramp |
| Skydeck | A walkable warehouse roof with north stairs, a south access ramp and perimeter guardrails |
| Rainline Metro | Surface stairs, an underground concourse, a lateral utility tunnel, and a concealed floodgate |

The map projects recorded road extents and the physical footprint of buildings. It switches to a
separate underground layer below the surface. The compass is tied to camera yaw. Landmark markers
change when Raven reaches their actual discovery volumes. Five of eight discoveries complete the
survey. Entering a marked checkpoint activates it for hard-fall or out-of-bounds recovery.

Street and underground bounds use a static 16 m X/Z collision grid. Physics and the camera retain
separate local query caches, so moving across a cell boundary costs a broad-phase update and a
stationary player reuses the result. Doors slide vertically with a moving collider and reopen if
closing would overlap Raven. Roof stairs and the loading ramp use short physical risers and a
headroom-checked character step.

## Visual and audio systems

The nighttime palette keeps cyan and violet accents, a world-aligned sky, distant silhouettes, and
fog. The underground view uses closer fog and hides the sky. Selected fixtures flicker and throw
brief sparks. Optional rain draws outside and is suppressed in sheltered locations. Low, Medium,
and High presets vary visible distance and optional detail. The existing renderer culls
off-screen and distant meshes, and scene objects reuse mesh and texture handles.

One native stereo stream mixes a looped original synthesizer score, four crossfading zone beds, rain,
and a fixed pool of one-shot voices. Distance attenuation and equal-power panning use a listener at
Raven's position and orientation. The pure `audio_model` contains bus and spatial math.
`SoundEvent` is the game-side boundary that future AI and Echo Vision systems can use.
Music, Effects and Master have separate controls. Master mute and bus changes fade in the stream.

| Source | Original procedural content |
| --- | --- |
| Downtown | Wind, electrical hum, distant robot chatter and intermittent radio bursts |
| Metro | Metal resonance and dripping water with two delay taps |
| Relay Works | Ventilation, machine harmonics and positional pulses |
| Skydeck | Stronger filtered wind and distant city hum |
| Other | Concrete and metal steps at walk and sprint cadences, jump, landing, rain, thunder, door motor, low-health heartbeat and menu chirp |

All audio is synthesized in `games/echocity/soundscape.cpp` using noise, oscillator envelopes and
delayed taps. No external tracks or recordings are used. The textures, meshes and signs are also
code-generated. The upstream MIT license and the existing raylib and dependency notices apply as
documented in [third-party notices](../THIRD_PARTY.md).

## Desktop playtest

From the Mac's logged-in Terminal session, launch the native executable.

```sh
cd /Users/namangoyal/Desktop/ECHOCITY
./build/release/games/echocity/EchoCity
```

1. Open the larger map with N. Visit the north spire, the Glass Exchange to the west, the works to the
   east, and the metro down the southeast approach. Confirm the compass, discoveries, and
   checkpoint changes. Secret markers appear only after discovery.
2. Walk down the metro stairs, use E at the tunnel door, and walk back out. Close a door while standing
   beneath it and check that it reopens. Use the outdoor stairs just west of the workshop entrance
   to reach the Skydeck and the west-side stair at the exchange for its roof. Try the south ramp up to the Skydeck and the smaller loading ramp east of Relay Works. Use V to switch cameras in each
   area and try moving against a perimeter wall.
3. Listen while walking and sprinting on the street and in the metro. Cross between downtown, the
   works, metro and rooftop to check the fades. Try jump, land and door cues. Turn toward and away from
   the machinery. Press R outdoors for rain and listen for occasional thunder. Press 1, 2 or 3 to
   select a volume bus, then [ or ] to change it. M toggles mute. The pause panel shows the settings.
4. Cycle F2 and check fog, detail, rain density and the FPS counter. Try `--low`, `--high`,
   `--rain`, and `--mute` as separate launch flags.

Headless checks exercise the movement, world, and audio model without opening a window or audio
device.

```sh
cmake --preset release
cmake --build --preset release --parallel 4
ctest --preset release -LE 'gpu|bench' --output-on-failure
ctest --preset release -L bench --output-on-failure
```

## Benchmarks

The checkout keeps a copy of the original Step 1D executable in its ignored release build folder.
The comparison alternates executable order and checks that the same number of scripted ticks
completed. The default headless path skips avatar poses and render-camera updates. Use
`--include-pose` to retain those presentation calculations in the Step 1E run, matching what the
Step 1D executable always does.

```sh
python3 tools/benchmark_echocity.py build/release/games/echocity/EchoCity-step1d \
  build/release/games/echocity/EchoCity --headless --include-pose --frames 1200000 --runs 5
python3 tools/benchmark_echocity.py build/release/games/echocity/EchoCity-step1d \
  build/release/games/echocity/EchoCity --headless --frames 1200000 --runs 5
```

Omit the headless flags and use `--frames 1200` for a windowed comparison in Terminal. The script
disables VSync and sound and includes application launch. The smoke route moves for the first
180 ticks and then spends the remaining ticks in a resting crouch. A CPU-only run does not measure
frame rate.

## Recorded verification

The native arm64 macOS release build passed. All 25 tests in the CI filter passed, including the
24 prior targets. The physics benchmark passed separately, and the upstream platformer kept its
known state hash `384cc663100828b0`. The new world suite passed 5 cases and 56 assertions,
including the metro return route, both roofs, both ramps, the secret room, collision boundaries,
checkpoints, door safety, and stereo gain and zone fades. The 180-tick smoke run reported
29 buildings, eight vehicles, and 268 colliders.

Five alternating trials per build used 1.2 million fixed steps on the same Mac.

| Headless workload | Step 1D median | Step 1E median |
| --- | ---: | ---: |
| Avatar pose and camera updates enabled in both versions | 1.248 s | 1.077 s |
| Step 1E skips presentation work and Step 1D uses its original headless path | 1.244 s | 0.318 s |

The controlled presentation workload completed about 14% faster. The second row also removes
presentation work in Step 1E, so it measures a different workload. Neither row measures graphical
FPS. The native executable and both upstream GPU-labeled tests timed out during macOS window
initialization in the automated session. Graphics and audible playback still require a desktop
check.

The [Step 1D hosted run](https://github.com/namangoyal176-10/ECHO-CITY/actions/runs/49346609882)
ended before any steps ran. GitHub reported that the job could not acquire a macOS ARM runner.

## Current limits

The world uses procedural fixed geometry, with box-based collision and representative interiors.
Spatial audio has stereo panning and distance falloff. It does not simulate acoustic occlusion or
general reverberation. The radio, machines and distant robot cues are synthesized prototypes.
Landmark discoveries and settings reset on restart. Android and Step 2 remain outside this milestone.
