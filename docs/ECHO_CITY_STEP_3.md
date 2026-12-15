# Step 3 — Meridian expansion

ECHO CITY 0.3.0 adds eight surface districts around the original Meridian map. The
continuous rectangular footprint is 492 by 522 metres, including the original core.
The new locations use original procedural geometry and the game's existing materials,
textures, licensed engine and synthesized sound library.

| District | Explorable location | Character and navigation |
| --- | --- | --- |
| Palewater Terrace | Terrace Apartments | Residential furniture, an emergency exit, external stairs and rooftop antenna |
| Aster Research Campus | Aster Field Lab | Workstations, stepped roof and a scannable rooftop cache |
| NEXUS Quarantine | Quarantine Security | Red perimeter lighting, controlled records room and encrypted incident log. The Afterlight Arcade holds the quarantine card. |
| Afterlight Market | Afterlight Arcade | Shuttered trade hall, neon roof, resource stashes and market incident log |
| Relay Industrial Yards | Relay Maintenance Depot | Vent housings, warehouse desks and crates, transport wrecks and machinery ambience |
| St. Vela Hospital | St. Vela Triage Ward | Triage beds, external stair and a separate powered lift with roof landing |
| South Rainline Metro | South Rainline Station and shelter | Descend from either end. Scan underground to decode the shelter gate, then use it. |
| Memorial Plaza | Memorial Civic Offices and plaza checkpoint | Civic frontage, memorial sculptures, checkpoint and incident log |

The major roads form a connected surface grid. The two South Rainline staircases
form a traversable underpass; the original Rainline mission concourse is reached
across the surface. The original five interactive buildings, larger Glass Exchange and
Relay Works, campaign missions and eight robot patrols remain in central Meridian.

## Streaming and compatibility

- The engine registers small CPU metadata for road and map bounds, collision boxes,
  door and lift state, and interactions at startup. A 16 m spatial grid serves the same
  fixed-step collision and camera code across the entire city.
- An exterior district loads within 55 m of its boundary and releases ECS entities beyond
  67 m. Facilities' furniture and partitions have a separate 36 m load and 47 m release
  radius. The central campaign scene stays resident. Shared meshes and textures stay
  in the renderer, and the existing frustum and distance filters still apply.
- Original stage IDs, checkpoint IDs, mission-item IDs and progress schemas are
  preserved. New pickups use distinct persisted bits, and secret discoveries use the
  existing map progress. Android settings migrate the previous rain toggle to the
  current Clear or Light Rain preset.
- The map shows district names and visited points. The compact map follows Raven; the
  expanded map covers the city, with a local view under either Rainline station.
- On desktop, **R** cycles weather. On Android, cycle the tile in **Pause → Settings**.
  Heavy rain adds bounded particles, wind and occasional distant light changes. Fog
  shortens visibility; Clear turns off precipitation. New road materials darken under
  rain. Close interiors shorten camera follow, suppress rain, and use the existing
  indoor audio crossfade. Graphics presets and independent audio volumes are retained.

## Launch and combined Android check

```sh
cd /Users/namangoyal/Desktop/ECHOCITY
./build/release/games/echocity/EchoCity
```

The debug APK path is `android/app/build/outputs/apk/debug/app-debug.apk` and the
unsigned AAB path is `android/app/build/outputs/bundle/release/app-release.aab`.
Run `adb install -r android/app/build/outputs/apk/debug/app-debug.apk` for the in-place
update. Stop on a signature conflict and retain the installed application and private data.

1. Start at Meridian Gate, open the full map, and follow a road across an original
   district boundary. Verify both camera modes and walk back across the same seam.
2. Enter and exit the triage ward. Use its lift, walk onto the roof, and return by stairs.
   Enter Afterlight Arcade, collect the card, then use it at Quarantine records.
3. Descend at South Rainline, use Echo Vision near the shelter gate and cross the tunnel.
   Pick up the case, save at Memorial Plaza, and verify the map and inventory after relaunch.
4. Compare Clear, Heavy Rain and Fog on Low and Medium. Check music, doors and lift cues
   with **Audio Test**. Repeat the [Step 2E OPPO checklist](ECHO_CITY_STEP_2E.md#install-and-verify-on-the-oppo)
   in the same 20-minute session, including multitouch, Home, screen lock and relaunch.
   Keep relevant `ECHO_PERF`, `ECHO_AUDIO` and Android crash entries.

## Open verification

The Step 2E report remains the record for unresolved OPPO crashes and freezes, touch and
camera feel, slow or dark rendering, missing audio, and unconfirmed building, Echo Vision,
mission and robot outcomes. The combined milestone test covers those same reports and
the expanded world. Current benchmarks are host CPU workloads. Android GPU time,
thermal behavior, audible playback, and a stability duration require a handset.

## Measured macOS results

The Release build passed the full headless CI selection (29 tests) and the separate
physics benchmark. The two desktop GPU-labeled CTests timed out during GLFW startup.
The graphical game launch also timed out after macOS window-service connection errors
in the automation environment, so this report has no gameplay screenshot.

| Workload, 1.2 million ticks per run | Step 2E | Step 3 |
| --- | ---: | ---: |
| Headless simulation, median wall time | 0.351 s | 0.375 s |
| Simulation, camera and poses, median wall time | 1.325 s | 1.373 s |
| Simulation, camera and poses, median peak RSS | 8.12 MiB | 8.36 MiB |

These are five interleaved measurements per build after one warm-up, using the same
fixed-step downtown smoke route. For the expansion-specific probe, build
`echocity_pursuit_bench` and run it with `--districts`. A 3,904-position sweep
observed at most three streamed districts and one streamed building interior
resident together, with 419 extra streamed mesh entities at the peak. The static
collision count changed from 821 to 1,360. These counts describe scene resources;
actual draw calls and GPU work depend on the view and device.
