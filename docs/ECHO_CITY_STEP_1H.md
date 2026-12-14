# Step 1H — Echo Vision and The Forgotten Signal

## Ability and balance

Press **Q** to scan from Raven’s current position. Each successful activation spends 20 of
100 suit energy. The wave expands to 25 world units in 0.82 seconds and leaves five seconds
of highlight time once fully expanded. The cooldown is 10 seconds from activation. Suit
energy recovers at 19 units per second after a 1.3-second rest from scanning, subject to the
existing sprint recovery and maximum. An attempted scan without enough energy or during
cooldown spends nothing. Pausing freezes the ability. Defeat clears the active scan and keeps
the remaining cooldown.

Cyan outlines trace nearby geometry. Red silhouettes and exclamation markers identify robots,
gold plus marks identify survival supplies, and purple markers identify mission items or hidden
routes. Cyan terminal and checkpoint markers use T and C, and doors use D. Detected robot markers
can appear through cover and follow a reached target until the scan expires. Solid geometry
continues to block ordinary enemy vision. The HUD shows live energy, readiness, cooldown, hostile
count and discovery feedback. The parameters use the requested initial balance.

Scanning creates a sound event at Raven’s position. Sentinels can investigate it within 18 units,
Hunters within 22.5, and Watchers within about 8.6. Occlusion reduces those ranges to 36 percent.
Watchers continue to ignore ordinary footsteps. A robot that hears only the pulse investigates the
origin. Its existing sight rules govern whether it confirms Raven’s position. Activation, wave,
hostile discovery, resources, secrets, low energy, readiness and expiration each have an original
cue. Spatial cues use the existing audio mixer.

## The Forgotten Signal

1. Use the expanded map (**N**) to find the Rainline transmission. Enter the Metro Concourse
   via the stairs at roughly **(18, 44)** in X/Z and follow the tunnel east. Use **E** on the
   existing tunnel access door if it is closed.
2. Decode the purple Rainline relay in the tunnel with **E**. Press **Q** nearby. When the wave
   reaches the concealed panel, its location becomes usable and persists in mission progress.
3. Open the maintenance panel with **E**. Use the service-room equipment as cover from the
   resident Sentinel. Take the access card from the west equipment cabinet and open the east
   archive bulkhead with **E**.
4. Recover the NEXUS fragment and return to a checkpoint after breaking confirmed contact.
   The Metro Concourse is the marked return point. Aster Recovery and Silent Infiltration
   keep their own objectives and rewards.

The reveal, card, fragment, completion state and checkpoint use the version 3 progress
payload. Versions 1 and 2 still load. An installed or running scan uses transient state.
The district now has eight authored robots, including the Rainline guard.

## Native architecture

`EchoVision` owns energy debit, the fixed-tick wave, cooldown and bounded scan results.
`EchoUpgrades` applies independent modifiers for radius, energy, time, cooldown and noise.
The desktop Q binding queues a request that the simulation consumes. A future touch binding
can emit the same request. No touch UI is included in this milestone.

The action index buckets X/Z once at startup. Activation tests only overlapping cells and
filters every result by true three-dimensional distance and current quest or inventory state.
It also uses the crew’s nearby query and the static collision grid. Geometry presentation
keeps the 18 nearest candidate bounds and clips their edges to the reached sphere.
Current scan candidates are captured once per activation. The expanding wave controls when
the player first sees a marker, and collected objects disappear from the overlay.

The renderer reuses one lazily loaded GLSL 330 program on Medium and High. The vertex shader
carries world position and the CPU-lit color. The fragment shader mixes a soft cyan shell and
light banding into the existing textured surfaces on the opaque pass. Shared robot meshes use
a fading red material tint. On High, a second shader shifts the world image horizontally by up
to 1.5 pixels in a narrow wave for the first 0.82 seconds. The HUD stays stable. The postprocess
uses a cached, resize-aware target. If optional shaders or that target are unavailable, the
batched lines and markers still render. Low quality uses short line rings and skips particles
and shaders. These paths require no new assets.

The enemy crew caches doors near each authored patrol region. Inactive or outer actors retain
the Step 1G simulation cadence, and distant model poses now update at 8 Hz. A robot pose reuses
its yaw rotation across all articulated pieces, and navigation compares squared distances before normalizing movement. The near guards keep their full-rate movement and
combat behavior. The regular scripted benchmark rarely engages a patrol, so the pursuit harness
runs a repeatable exposed route near Relay Freight and checks the number of pursued ticks.

## Desktop checks

```sh
cd /Users/namangoyal/Desktop/ECHOCITY
./build/release/games/echocity/EchoCity
./build/release/games/echocity/EchoCity --signal-drill --high
./build/release/games/echocity/EchoCity --signal-drill --low
```

Run one command at a time. The drill starts just west of the underground relay and sets the
Metro Concourse checkpoint for the session. It skips save reads and writes.

- Press **Q** in High and Low. Check the cyan world sweep, red hostile marker, 20-point energy
  debit and cooldown. Look through cover to compare the marker and robot visibility.
- Sprint to drop below 20 energy, release Shift and press **Q** before the suit recovers.
  Check the low-energy cue and retry after readiness. Press Q twice during one cooldown to
  confirm there is a single pulse.
- Decode the relay and compare the closed wall before and after scanning. Complete the
  card, chamber and delivery sequence. In standard mode, quit and relaunch after obtaining
  the card, then verify progress and checkpoint recovery.
- Compare scanning near the guard with scanning behind cover. Listen for the pulse and robot
  investigation, and verify the previous footsteps, ambience and suspense track.
- Review the normal Aster and Relay objectives and confirm their progress after a normal launch.

## CPU benchmark commands

Build the optional pursuit runner with `cmake --build --preset release --target echocity_pursuit_bench`.
The reproduction uses an archived Step 1G checkout at commit `4d01b76` with the same harness
source and target definition. The ordinary cases use saved Release executables and the existing
headless smoke route. The pursuit runner times crew simulation and model posing, excluding
startup, and spends most of each cycle in confirmed pursuit.

```sh
python3 tools/benchmark_echocity.py build/release/games/echocity/EchoCity-step1g \
  build/release/games/echocity/EchoCity --headless --frames 1200000 --runs 5
python3 tools/benchmark_echocity.py build/release/games/echocity/EchoCity-step1g \
  build/release/games/echocity/EchoCity --headless --include-pose --frames 1200000 --runs 5
python3 tools/benchmark_echocity.py /path/to/step1g/echocity_pursuit_bench \
  build/release/games/echocity/echocity_pursuit_bench --pursuit --frames 1200000 --runs 5
```

### Measured CPU timings

The same Mac ran five alternating runs per build and workload, at 1.2 million fixed ticks
per run. The reported values are median seconds.

| Workload | Step 1G | Step 1H | Median change |
| --- | ---: | ---: | ---: |
| Ordinary exploration, simulation | 0.353 | 0.351 | −0.6% |
| Ordinary exploration, simulation, poses and camera | 1.441 | 1.316 | −8.7% |
| Active pursuit, crew simulation and poses | 2.825 | 2.135 | −24.4% |

The simulation-only samples overlap and show essentially flat performance. Both pursuit builds
spent exactly 960,000 of 1.2 million ticks in confirmed pursuit on every run. The pursuit
harness excludes the rest of the game loop. None of these runs used a window or submitted GPU
geometry. Earlier Step 1F medians (0.304 s simulation, 1.024 s with poses and camera) remain
historical context for the Step 1G regression. Step 1H reduced the measured overhead against
Step 1G without bringing the ordinary route back to those Step 1F timings.

## Verification on macOS

The Release build produced a native arm64 executable. All 28 CI-filtered test targets and the
separate physics benchmark passed. The Echo Vision suite passed 65 assertions, the world suite
passed 273, and the integrated smoke run revealed Rainline’s route while consuming suit energy.
The unchanged upstream platformer bot reached its goal with hash `384cc663100828b0`.

An offscreen Apple OpenGL 4.1 context compiled and linked both GLSL programs. A framebuffer
readback of the surface pass measured a cyan crest pixel of RGB (42, 120, 128) and a distant
pixel of (46, 47, 47). The game, upstream renderer and raylib audio desktop probes timed out
during GLFW initialization with a macOS `com.apple.hiservices-xpcservice` connection error.
Interactive graphics, audible playback, and graphical FPS still need the desktop playtest.

The previous [Step 1G hosted CI run](https://github.com/namangoyal176-10/ECHO-CITY/actions/runs/49369495117)
passed its macOS build and tests. Step 1H retains the workflow and adds the ability tests and
integration smoke to its existing filter.
