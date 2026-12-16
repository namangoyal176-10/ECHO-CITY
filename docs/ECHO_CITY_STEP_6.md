# ECHO CITY 0.6.0 — The Machine Hunt

## Launch

```sh
cd /Users/namangoyal/Desktop/ECHOCITY
cmake --preset release
cmake --build --preset release --parallel 5
./build/release/games/echocity/EchoCity
```

Run `./build/release/games/echocity/EchoCity --machine-drill` to start at the
Signal Heights safehouse with temporary progress. Launch normally to save
mission completion and rewards.

## Play The Machine Hunt

1. Track **The Machine Hunt** in the journal. The disabled dispatch terminal is
   inside the Signal Heights service yard. Enter by either side and use the
   equipment cabinets as cover. The original patrol routes outside the yard
   remain active.
2. Reroute power with the existing symbol circuit. The terminal powers the
   archive light and temporarily shuts down the Stalker for 22 seconds.
3. Scan near the bay to decode the concealed hatch. Open it, take the patrol
   data, and choose either alley to leave the yard.
4. Break pursuit and upload at the Signal Heights safehouse or another
   checkpoint. The upload awards two suit credits, a medkit, and an energy cell.
   The dispatch hack awards an additional credit. The mission can be finished
   without weapons.

The [README control table](../README.md#launch-echo-city-on-macos) lists the
complete bindings. Use **L** for the journal, **E** to interact, **1–4** in
the circuit, **Q** for Echo Vision, **Ctrl** to dodge, and **G** to activate an
unlocked shield. On Android use **Pause → Mission Log**, **Use**, the circuit
symbols, **Echo**, and the equipped suit button. The touch pad uses the
existing layout and visual style.

## Enemy behavior and presentation

| Robot | Encounter behavior | Visual cues |
| --- | --- | --- |
| Sentinel | Street and building patrols, investigates sound and shares verified sightings | Armored biped with mechanical joints, optical bar, and articulated attack windup |
| Watcher | Flying patrol, altitude changes to inspect roofs and last-known positions, longer-range radio | Twin ducted fans, gimbaled optic, spinning vanes, and shutdown or restart pose |
| Hunter | Slow heavy patrol, longer pursuit, then repositioning during strike cooldown | Broad shoulder casings, visible rear core in Echo Vision, charge and pulse telegraphs |
| Stalker | One fixed deployment in the service yard, fast on foot and sensitive to quiet noises | Low quadruped silhouette with swept legs, narrow scanner, and articulated gait |

`security.cpp` handles fixed-tick state transitions and navigation.
`crew.cpp` schedules sensing, routes confirmed alerts after unit updates,
manages the roster and positional cues, and poses the robots. Suspecting
a sound prompts an investigation. A confirmed sighting can mobilize
neighboring patrols, which receive separate search lanes. Breaking line of
sight leads to search and eventually return to patrol. Detection range,
acquisition speed, hearing, and pursuit persistence vary by robot and posture.
Ground units pursue over supported floor patches. Watcher altitude changes
are bounded and checked with a 3D sweep. A* routes cache the latest start,
goal and blocked-cell combination per patrol. Live movement also checks
doors and lift gates.

Hunter attacks lock a target point during the warning, then check the
impact area, elevation, range, and line of sight. Dodge or use cover during
the windup. The shield reduces damage through Raven’s existing protection
calculation. The exposed core remains an Echo Vision clue for future combat.
A successful terminal jam clears the affected unit’s alert and animates a
shutdown, followed by recovery and a return to patrol. All new geometry and
synthesized sounds are original. Asset provenance is in
[THIRD_PARTY.md](../THIRD_PARTY.md).

Campaign writes use progress v6. The loader accepts v1–v5 saves. Previous
save readers do not recognize v6.

## Manual acceptance

- Run both service-yard approaches. Trigger the Stalker with a sprint or slide,
  then lose it behind the solid cabinets. Try a wrong sequence before completing
  the circuit and watch the shutdown and restart.
- Watch a rooftop Watcher while climbing in Signal Heights. Compare exposure on
  the roof with cover under solid overhead geometry.
- In Relay Freight, wait for a Hunter’s ground marker. Dodge out of the marked
  point, then repeat with the shield active. Verify Echo highlights its core
  and defeat returns Raven to the active checkpoint.
- On Android, steer and rotate the camera with separate fingers while using
  the suit button. Verify circuit readability, audio and frame pacing before
  treating the package as device-tested.

Ground patrols use local authored grids and stay on their assigned floor.
Watchers can change altitude within their patrol envelope. They use a local
horizontal route graph with vertical collision checks.

## Verification and measured performance

The native macOS Release build passed 32 of 32 headless CTests and the separate
physics benchmark. The focused ASan/UBSan run passed all 11 entries. The new
tests cover ceiling-limited drone flight, Hunter windup and evasion, shield
damage reduction, Stalker sensing and shutdown, coordinated search, and the
Machine Hunt routes, hatch, Echo clue, quiet upload and save round trip.

The crew benchmarks use the same harness and Release settings on this Mac,
with the Step 5 source at `1f6b50a`. Each row is the median of five paired,
warmed 120,000-tick runs. Pose updates run on the CPU and rendering is disabled.
The pursuit and group routes both reached four active units. The yard gained
a fourth active unit in Step 6 and generated pursuit where the Step 5 build
had none.

| Crew workload | Step 5 | Step 6 |
| --- | ---: | ---: |
| Ordinary exploration | 0.055987 s | 0.058524 s |
| Relay Freight pursuit | 0.231265 s | 0.187595 s |
| Group encounter with repeated sprint noise | 0.235072 s | 0.193752 s |
| Signal Heights yard | 0.249844 s | 0.168535 s |

Seven paired, warmed 24,000-tick runs of the whole-game smoke path measured
median process CPU time of 0.065508 s → 0.067684 s for simulation and
0.246230 s → 0.250761 s with the camera and Raven pose workload included.

The ARM64 debug APK and unsigned release bundle build with Android SDK 36 and
NDK 28. The APK is version 0.6.0, version code 8, with package ID
`com.namangoyal.echocity`. The existing Android device checklist remains open.
The macOS graphical launch and both GPU-labeled CTests timed out in GLFW
initialization, leaving visual, audio and frame pacing checks for interactive
testing. No physical Android measurements were collected.
