# Phase 10B · Enemy pursuit and combat

## What made the Market Patrol passive

The opening player position was at Z 36.0. The old patrol engagement bounds began at Z 36.9, so both robots rejected the player position even with clear sight. The original input regression walked into the engagement area and shot the patrol without requiring enemy attacks.

Moving forward exposed a second fault. A robot receiving an ally's alarm could leave Alert for Investigate even when it already saw the player. Two robots with full suspicion could repeatedly reset each other's Alert timer and never enter Pursue. The reproduction logged clear sight, full suspicion, zero attacks and full player integrity. The Quick Battle patrol had its own active tick. The ambient and tutorial combat switches did not control these actors.

The opening routes now run along unobstructed street lanes, and the engagement area includes the starting position and the south approach. Shared alerts give a robot a location to investigate when it lacks direct contact and do not interrupt a committed attack or alert.

## Encounter changes

- **Sentinel** closes distance, uses energy projectiles and switches to contact strikes at close range. **Watcher** advances into firing range, searches around its last sighting and banks into lateral repositioning between aimed shots. Telegraphs lock before the shot so breaking sight or moving out of the line works.
- **Stalker** closes quickly and sidesteps after some hits. It alternates strike windups, with time to recover between attacks. **Titan** advances behind its shield, changes shield color while winding up, and is vulnerable after Suit Pulse or a flank.
- **Guardian** retains its three warning patterns, damage phases and Pulse-gated core. The existing rig now braces differently for each warning and recoils on impact.
- Quick Battle actors, Stalker and Titan use collision-aware local steering. They hold a short detour around obstructions instead of choosing a different heading every tick. The existing navigation regions still serve other authored routes. Enemy separation, last-known-position searches, brief squad warning delays and melee ground cues support readable fights.
- Easy reduces pressure, and Hard shortens warning intervals and recovery while increasing damage and chase speed. Hard preserves Normal enemy integrity. Use **F2 / SET → Restart Quick Battle** to restart the current Standard or Elite run and keep its current difficulty. The objective counts both street patrol robots. Existing first-clear rewards and campaign save isolation are covered by regression tests.

## Verification

The 32 previous local regression runs passed. The new Phase 10B regression also passed. The tests use ordinary desktop or simulated touchscreen input to exercise combat, and separate fixtures protect personal profiles.

| Scenario | Headless result |
| --- | --- |
| Stand at the market spawn on Normal | First enemy hit at 2.00 s. Sentinel and Watcher both fired without player provocation. |
| Retreat and break contact | Sentinel moved 2.01 m and Watcher 1.26 m from their sampled starting positions. Player took no damage during the tested cover window, and enemies lost visual contact and searched or returned. |
| Pause and restart | Current fight reset to full player integrity and zero defeats. Campaign fixture remained byte-identical. |
| Nova, touch input | Concurrent movement, aim and fire worked. A patrol target took damage and its defeat advanced the objective. |
| Normal and Elite completion | Both variants finished, including the escort and saved rewards. Stalker and Titan each attacked. Moving off the Titan's warning line avoided its hit, then Pulse exposed the shielded target for defeat. |
| Guardian | A real sweep hit a stationary operative. A Pulse exposed the core and a normal weapon shot damaged it. Existing boss and chapter regressions also passed. |
| Difficulty | First hit was 12 damage at 2.47 s on Easy and 22 damage at 1.68 s on Hard, in simulated time. |

Both the Mobile and Compatibility graphical launches exited with status 134 before rendering a frame in the automation environment. ADB showed no connected phone. There are no new screenshots, physical-device results, GPU timings or visual animation measurements for this phase.

## Launch and Android evaluation

```sh
godot_bin="$HOME/Documents/Codex/2026-12-14/set-up-my-existing-echocity-folder/tools/Godot-4.7/Godot.app/Contents/MacOS/Godot"
"$godot_bin" --path "$HOME/Desktop/ECHOCITY-GODOT-PROTOTYPE"
```

Choose **Quick Battle**. Wait to see the openers fire, retreat along the street and take cover, then clear the patrol and follow the Depot objective. In Elite, move across the Titan's warning line before trying Pulse. Use **F2 / SET** to restart.

The signed arm64 build is `ECHO-CITY-v0.10.1.apk` on the Desktop. It uses the existing evaluation application ID `com.namangoyal.echocity.evaluation.phase10eval`, version code 27 and the same Phase 10 evaluation signer. Android signature schemes v2 and v3 and ZIP alignment passed. Install over the 0.10.0 evaluation to keep evaluation progress. The separate 0.9.11 production app can remain installed with its own saves. The original production signer is still unavailable.
