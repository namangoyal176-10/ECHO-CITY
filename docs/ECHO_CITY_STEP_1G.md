# Step 1G — Robot security and Silent Infiltration

## Security roster

| Unit | Count | Role |
| --- | ---: | --- |
| Sentinel | 4 | Ground patrols with black plating and red visors. They investigate sound, warn, pursue and swipe in melee. One patrol covers the Helix lobby. |
| Watcher | 2 | Outdoor hovering scanners with rotating pods and a red sensor. Short-range vision can relay an alert, and the drone cannot inflict damage. |
| Hunter | 1 | Heavy, slower armoured unit on Relay Freight’s ground floor. Its larger swing has a longer warning and deals more damage. |

Seven is the authored roster. The full-rate count depends on Raven’s position. Nearby units use
the fixed tick, outer patrols update at a lower rate, and distant sectors sleep. F1 shows the
nearby full-rate count. Visible units beyond 42 m update their poses at 12 Hz, and mesh parts
are hidden beyond 82 m. Units stay on authored ground floors or outdoor flight lanes. They use the
existing static collision grid for sensing and movement, with the current position of opening
doors included in local queries.

## Detection, movement and damage

`security` manages reusable robot state, navigation, and noise events. `crew` places the roster,
handles audio, and poses shared low-poly meshes. The state machine includes Idle, Patrol,
Suspicious, Investigate, Alert, Chase, Attack, Search and Return. Actors accumulate suspicion
inside a range-limited cone with clear sight. Crouching reduces detection range and accumulation.
Footsteps, sprinting, takeoff and hard landings have different hearing radii. Obstacles block vision
and muffle hearing. The Watchers rely on sight. A confirmed alert sends the last known position
to nearby units. Losing sight leads to search and then a return to the patrol route.

Navigation bakes a small four-neighbor graph per authored area. Every node and edge checks body
clearance, and ground nodes require a supported surface. Routes are found with breadth-first
search when a destination changes or a refresh is due. Traversal rechecks local obstacles.
Vision refreshes at about 9 Hz nearby or 4 Hz at the outer range. Sound uses a bounded pulse
buffer, and the existing positional mixer reuses its voice pool.

Sentinel and Hunter strikes have a warning sound and a visible wind-up. Impact checks range
and sight again. Each robot has a cooldown, and Raven has a brief grace period after a hit.
Defeat uses the original checkpoint recovery. Headless tests exercise these rules without a
sound device. Future Echo Vision code can use the noise buffer, per-agent awareness, the
nearby-unit query, and a timed highlighting hook.

## Silent Infiltration

Use the map to approach the **Relay Freight** perimeter from the southwest. Stay out of the red
Watchers’ sight and use the walls and freight bays to break contact. Walking and crouching help
avoid drawing the Sentinels to your position.

1. Enter the marked Relay sector. The Silent Infiltration objective updates.
2. Enter Relay Freight through the main entrance or the south emergency door. The NEXUS bay is off
   the ground-floor corridor. If its interlock is engaged, retreat behind cover until confirmed
   detection clears, then use E.
3. Collect the NEXUS module. Leave the building and deliver it with E at an activated or available
   checkpoint beyond confirmed pursuit. Meridian Gate remains the marked return waypoint.

Raven can complete the mission without weapons. Aster Recovery remains independent. The updated
save payload adds a separate NEXUS stage and still reads Step 1F saves. Existing Aster progress,
discoveries and inventory are retained.

## Audio and desktop testing

The original environmental tracks continue underneath original positional robot footsteps,
heavy mechanical movement, drone hum, scan, suspicion, detection, radio alert, pursuit, attack
warning, strike, damage and escape sounds. The exploration score crossfades to an original
suspense arrangement as danger rises, and fades back as it clears. The existing master, music
and effects controls still apply. See [Third-party notices](../THIRD_PARTY.md) for sources.

Run the native build in macOS Terminal.

```sh
cd /Users/namangoyal/Desktop/ECHOCITY
./build/release/games/echocity/EchoCity
```

For a quick security check near Relay Freight, use a fresh session with saved progress disabled.

```sh
./build/release/games/echocity/EchoCity --yard-drill
```

- Use N to see Relay Freight and the active mission marker, then head north from the drill spawn.
  Compare a crouched approach with a sprint across an exposed lane. Confirm the Hidden,
  Suspicious, Detected and Pursued indicators and let an alerted patrol search behind cover.
- Watch an armoured unit telegraph a strike and step out of range. Let a strike land in a separate
  trial and confirm health damage, the hit cue and checkpoint recovery.
- Complete the NEXUS route through either entrance and confirm the module and completion feedback
  at a checkpoint. Use the standard launch to check persistence and the existing Aster mission.
- Listen for positional movement, scanning and alert cues, and confirm that the suspense track
  fades back into the exploration score after contact is lost.

## Verification

The Apple silicon macOS Release build produced an arm64 Mach-O executable. All 26 CI-filtered
CTest targets passed, including the previous 25 and the new security target. The physics benchmark
passed separately. The 180-tick EchoCity headless smoke passed, and the upstream platformer bot
reached its goal with the expected deterministic hash `384cc663100828b0`.

The bounded EchoCity, upstream renderer, and raylib audio desktop probes each timed out during
GLFW initialization from the agent environment. They logged an invalid connection to
`com.apple.hiservices-xpcservice`. Use the Terminal instructions above to verify the interactive
graphics, audio, and mission experience on the local desktop.

GitHub’s [Step 1F CI run](https://github.com/namangoyal176-10/ECHO-CITY/actions/runs/49362975800)
passed its macOS build and test job. An earlier run whose
[hosted runner was never assigned](https://github.com/namangoyal176-10/ECHO-CITY/actions/runs/49351354583)
reported macOS ARM64 capacity constraints. Step 1G keeps the existing hosted workflow and test filter.

## Benchmark method and limits

The saved Step 1F executable remains in the ignored release folder as `EchoCity-step1f`.
The same bounded headless route runs in both builds. Five runs per build alternate order. The
simulation-only and pose-and-camera workloads report median wall time including launch.

```sh
python3 tools/benchmark_echocity.py build/release/games/echocity/EchoCity-step1f \
  build/release/games/echocity/EchoCity --headless --include-pose --frames 1200000 --runs 5
python3 tools/benchmark_echocity.py build/release/games/echocity/EchoCity-step1f \
  build/release/games/echocity/EchoCity --headless --frames 1200000 --runs 5
```

| Headless workload | Step 1F median | Step 1G median | Change in median wall time |
| --- | ---: | ---: | ---: |
| Simulation only | 0.304 s | 0.348 s | +14.5% |
| Simulation, pose and camera | 1.024 s | 1.412 s | +37.9% |

The common route spends most of its time near Meridian Gate outside active patrols. The security
and world tests separately exercise active agents. No headless test establishes graphical FPS or
audible output. The prototype has no cross-floor robot navigation, door-opening robots, Raven weapon
system, or complete Echo Vision mode.
