# Phase 10 · Meridian Market Quick Battle

## Play on macOS

```sh
godot_bin="$HOME/Documents/Codex/2026-12-14/set-up-my-existing-echocity-folder/tools/Godot-4.7/Godot.app/Contents/MacOS/Godot"
"$godot_bin" --path "$HOME/Desktop/ECHOCITY-GODOT-PROTOTYPE"
```

1. Choose **Quick Battle** in the lobby. Raven starts armed, supplied and beside the market patrol. If Nova is unlocked in your profile, the existing operative selection also applies to Quick Battle.
2. Aim with the right mouse button and fire with the left. Use **R** to reload, **F** to melee and **Q** for Suit Pulse. On mobile, use the left stick, drag on the right to look and tap the matching combat controls. **E / USE** opens the marked field aid box. Take cover behind the planters and street props.
3. Clear the Sentinel and Watcher, cross the marked Copperline alley and enter Dispatch Depot. Clear the Stalker, signal the technician with **E / USE**, escort them through the north shutter, then confirm extraction. **M / MAP** shows the route, robots and aid point.
4. The first clear grants 60 XP and 3 salvage and unlocks the Elite run. Elite adds a shielded Titan to the route. Use Pulse or attack from its flank. The first Elite clear grants 100 XP and 4 salvage. Replay either version, choose another unlocked weapon or use salvage to calibrate a weapon from the Quick Battle screen.

Quick Battle starts directly in the district. The existing Story Campaign tutorial skip remains available. Quick Battle health, ammo and checkpoints are session-local. First clears and calibration update the existing Free Roam profile, while campaign saves are independent.

## Changes to the district and combat

Meridian Market has differentiated brick and concrete façades, distinct rooflines and ground-floor frontage, streetside planting, more street furniture, and an accessible service warehouse. The Depot's covered shutters, roof, interior lighting and nearby machinery identify it both from the street and during combat. Cover and approach paths have physical collision, and the map uses the corresponding footprints, alley and door positions. Planting uses instanced meshes. Fog and exposure were adjusted locally. The surrounding city and its streaming extents remain in place.

Quick Battle uses the shared weapon, Pulse, damage, feedback and enemy behavior, with clearly marked threats and stage objectives. It adds the Depot escort and an Elite challenge within the same playable district. Raven and Nova share the existing rig paths with improved reverse aiming gait, smoother aim transitions, steadier arm recoil and revised reload poses. Mobile keeps its adjustable touch layout and simultaneous controls, with a more legible fire icon and active states for aim and crouch. Existing story levels, modes, vehicles, weapons and saves remain available.

## Assets and licenses

The six new 1K textures are Poly Haven's Concrete Floor and Red Brick 03, each with albedo, tangent-space normal and packed ambient-occlusion, roughness and metallic channels. They use GPU-compressed mobile imports. The market layout and new geometry are original, with licensed library props and vegetation reused from earlier phases. The existing rigs and sound library remain the source for character and audio content.

- [New texture notices](../assets/market_renewal/PolyHaven-LICENSE.txt)
- [Existing asset notices](../assets/Prototype-LICENSE.txt)

## Verification

All 32 local headless regression runs passed, including campaign, streaming, vehicles, mobile controls and the new Quick Battle test. The new test uses desktop inputs through the game to visit the aid box, clear both encounters, escort the technician, verify first-clear rewards and buy a calibration. The campaign save was byte-identical afterward. This scripted run first hit an enemy after 1.98 seconds of simulation, then cleared Normal in 19.27 seconds and Elite in 26.62 seconds.

| Workload | Median CPU time | Median peak RSS |
| --- | ---: | ---: |
| Phase 10 showcase, 1,800 physics ticks | 1.78 s | 444.77 MiB |
| Phase 10 Normal and Elite input regression | 2.59 s | 455.03 MiB |

Each median is from three macOS headless runs under Godot 4.7. Mobile and Compatibility launches in the automation environment exited before rendering a frame, and ADB listed no device. A five-minute graphical playthrough, screenshots, Android installation, touchscreen ergonomics, audio mix, rendered FPS, and thermal behavior remain unverified. The art pass covers Meridian Market. The animation pass refines selected shared motions and leaves broader melee and vehicle animation work for later.

## Android evaluation build and signing

The existing 0.9.11 APK's public signing certificate has SHA-256 fingerprint `bbd32fd1ca95cd193280ef0bbf819815e9f5e795a26148a91f45233b0b4fd284`. No accessible candidate matched it. The search included both project paths, Documents and Codex directories, Android directories, local Godot data, temporary folders, and available backups. macOS privacy controls blocked enumeration of the Trash and Desktop root. The directly named projects and APK remained accessible. Time Machine reported no backup directory or local snapshots.

**ECHO CITY Phase 10 Eval** is version 0.10.0, build 26, for arm64 Android (API 24 minimum). Android signature schemes v2 and v3 and ZIP alignment were verified. The evaluation preset uses `com.namangoyal.echocity.evaluation.phase10eval` and its own signing key. It installs alongside the original and uses a separate Android save sandbox. The original package ID remains `com.namangoyal.echocity.evaluation.phase3i`; updating that installation requires the original signing key.

The APK is on the Desktop as `ECHO-CITY-v0.10.0.apk`. With a connected and authorized phone, install it with the Android SDK's `adb install "$HOME/Desktop/ECHO-CITY-v0.10.0.apk"`, then open **ECHO CITY Phase 10 Eval**. The new key and its password file are secured locally outside this repository and temporary directories.
