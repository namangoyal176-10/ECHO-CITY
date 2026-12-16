# ECHO CITY 0.7.0 — Operation Blackout

## Launch on macOS

```sh
cd /Users/namangoyal/Desktop/ECHOCITY
cmake --preset release
cmake --build --preset release --parallel 6
./build/release/games/echocity/EchoCity
```

Run `./build/release/games/echocity/EchoCity --combat-training` to start with
three weapons and a shield in the isolated range. Press **F4** in live macOS play
to enter the range or return to the campaign. Alternatively use `--blackout-drill`
to start at the Watchline evac point and play the mission with temporary progress.

The Android debug APK supports a separate training launch.

```sh
adb shell am start -S -n com.namangoyal.echocity/.EchoActivity --ez combat_training true
```

## Controls and armory

| Action | macOS | Android after the first unlock |
| --- | --- | --- |
| Fire | Left mouse | Hold Fire |
| Aim | Hold right mouse | Tap Aim to toggle |
| Reload | R | Reload |
| Equip | 1–3 or mouse wheel | Switch or Kit → Armory |
| Draw or holster | Tab | Switch equips the next available weapon |
| Open armory | B | Kit → Armory |
| Preview and equip | 1–3 to preview, Enter to equip | Tap a weapon |
| Upgrade | 5–9 in the armory | Tap the upgrade’s button |
| Weather and audio | T cycles weather. Alt+1–3 selects the volume bus. [ and ] adjust it. | Pause → Settings |

Use the [full control list](../README.md#launch-echo-city-on-macos) for movement,
parkour, shield, Echo Vision, mission log, camera, and accessibility options.

| Weapon | Magazine / max reserve | Base reload | Use |
| --- | ---: | ---: | --- |
| ECHO-X1 | 16 / 64 | 1.15 s | Cyan medium-range pulses |
| INFERNO | 6 / 30 | 1.48 s | Four orange plasma bolts per charge at close range |
| THUNDER | 3 / 12 | 1.72 s | Blue energy that shuts down a surviving robot for 3.8 s |

The armory rotates original 3D previews and shows each weapon’s stats. Spend
salvage on capacity, reload speed, damage, THUNDER shutdown time, or the weapon’s
alternate finish. A purchased finish is applied to that weapon. Ammo, equipped
weapon, upgrades, salvage, cosmetics, and mission flags are saved in progress v7.
The loader reads v1–v6 campaign files. V7 files require the Step 7 reader.

## Operation Blackout

1. Track **Operation Blackout** in the journal. Read the Watchline evacuation
   orders and retrieve the ECHO-X1 from the cradle inside the annex.
2. Alternate cover positions to defeat both annex guards. Use the ramped cover,
   aim while crouched, and break line of sight before reloading. The locker beside
   the east approach contains INFERNO; the nearby cell bank replenishes ammunition.
3. Use Echo Vision near the northwest wall to reveal the power vault. Open the
   hatch and take the power module.
4. Use the NEXUS disconnect. The security lamp powers down and the maintenance
   exit can be opened. Break contact and upload at a checkpoint to earn THUNDER
   and salvage.

Use the training reset panel near the starting point to reset targets and
replenish reserve ammunition and suit energy. The range has a ground target
and a flying target. Use it to practice switching, aim, shield, Echo, and EMP
shutdown and recovery.

## Implementation

- `combat.cpp` owns the released weapon catalog, unlock and upgrade rules,
  magazines, reload and fire timing, the 64-bolt pool and segment collision.
  The simulation takes commands and collision snapshots without raylib input
  or draw calls. Future weapon identifiers reserve room for SHADOW, PHANTOM,
  VOID, and NEXUS DESTROYER.
- `main.cpp` adapts desktop and mobile input, traces the view to resolve
  aim, and sweeps projectiles against static colliders, doors, lift gates, and
  live robot bounds. The fixed tick caps active projectiles, effects and
  per-tick impact audio. `security.cpp` owns robot health, armor, hit reactions,
  defeat, and EMP recovery. Echo exposes a Hunter’s core during its attack
  cycle. Raven’s existing shield absorbs incoming damage.
- `weapons_view.cpp` assembles and reuses low-poly weapon shells and emissive
  components. Third-person weapons use Raven’s animated hand attachment.
  First-person presentation uses a camera-space model. Aim, hold, holster,
  equip, weapon-specific discharge and reload clips layer over locomotion.
  The second hand follows an authored pose. Low quality limits spark and trail
  geometry.
- All new models, animation clips and synthesized sounds are original. The
  existing suspense mix follows recent combat activity and patrol detection.
  See [asset provenance](../THIRD_PARTY.md).

## Interactive acceptance

On macOS, draw and reload while walking, sprinting and crouching. Confirm the
crosshair lands hits on visible targets in both camera views and a closed door
stops projectiles. In training, check each weapon, the moving weapon attachment,
Hunter-style Echo indicators in the campaign, the shield, and the reload cues.
On Android, keep move and look under separate fingers while holding Fire; tap Aim,
Reload, and Switch. Verify visual scale, audio and frame pacing on the phone.

## Verification and performance

The native macOS Release build passed all 34 headless CTest entries and the
separate physics benchmark. ASan/UBSan passed all 13 focused 3D entries.
Tests cover reload timing, independent ammunition, swept cover collision,
armor and EMP, shield damage, save migration, mission completion and
touch ownership. The Watchline geometry test walks both entrances and
verifies the vault and the maintenance exit.

Seven warmed measurements per workload used 24,000 fixed ticks on this Mac.
The exploration route and steps are identical in the Step 6 and Step 7
executables. The new combat route uses the isolated range and periodically
resets it to sustain firing and reloading. Both workloads include Raven’s
CPU pose updates.

| Workload | Median process CPU time | Median peak RSS |
| --- | ---: | ---: |
| Step 6 exploration and poses | 0.276740 s | 10.391 MiB |
| Step 7 exploration and poses | 0.286920 s | 10.609 MiB |
| Step 7 combat and poses | 0.385184 s | 9.625 MiB |

One full combat run recorded 1,595 discharges, 320 robot hits and 81 completed
reloads. GPU rendering and Android runtime performance were outside these
benchmarks. The graphical macOS launch and both GPU-labeled CTests timed
out during GLFW initialization. Device play, screen appearance, and audio
remain to be checked interactively. The [Android device checklist](ECHO_CITY_STEP_2E.md)
still applies.
