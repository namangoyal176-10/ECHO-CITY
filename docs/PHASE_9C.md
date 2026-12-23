# Phase 9C · Field operations

## Why the city appeared empty

- Android already routed cold starts to the menu in 0.9.8. The earlier launch-argument repair remains in place. The first story mission intentionally disables combat while Raven learns movement and reaches the Relay Safehouse. That made a peaceful opening easy to mistake for the entire game.
- Free Roam highlighted the clinic and local services. It lacked a marked initial street fight. Some streamed guards also required Raven to be in a distance band outside their inner spawn radius. A player resuming close to those sites could miss their encounter.
- Story objectives, regional missions, and training were spread across different screens and map labels. The Dispatch Board links the story, eight Free Roam contracts, and Survival. Selecting a Free Roam contract loads its real tracking target.

## What's playable

- Cold launch opens Field Operations. Pick a mode and press **Start Game**. Drag Raven's rigged 3D preview to inspect it, edit your callsign, and check level, rank, and equipment. The Armory previews the three equipped weapon options separately. The Characters panel keeps the existing unlocked outfits, visors, and helmets.
- **Missions** shows story difficulty, objectives, and rewards, plus the original ten campaign missions and the new Relay Road Patrol. After **The Awakening**, the completion screen offers the next story mission, the road patrol, or weapons practice.
- In **Free Roam**, follow the north road from Relay Safehouse to the crossing. The patrol has an in-world sign, a marked boundary, and a reachable approach line on the map. Wait for the Sentinel's windup, disrupt it with Pulse, and defeat it with a weapon. The one-time contract restores 18 integrity and records 20 XP and one salvage in the Free Roam profile.
- **MAP** shows nearby contacts, streamed supply caches, tracked objectives, vehicle locations, safehouses, and discovered Echo Memories. At closer zoom, building and grove footprints use actual local geometry and the same procedural layout as streamed terrain. Pan, zoom, tap a contract to track, or tap terrain to place a pin. The patrol has an authored route through the crossing. Other dashed guides give the direction to the target. Turn on **Rotate minimap with heading** in Settings if preferred.
- **Automatic sprint** is optional. Full-stick movement triggers it outside aim. A **HEAL** control appears on foot with a field cell in inventory. Field cells honor suit integrity upgrades. Existing separate movement, look, aim and fire input, adjustable size, position, opacity, and aim assist are available in the settings.
- **Rewards** and **Armory** show earned salvage, XP, weapon statistics, and upgrades. Each 200 XP raises player level. Echo Pulse upgrades add 0.30 seconds of disruption per tier. One calibration per weapon adds 8% damage. Existing suit, replay, and save behavior is preserved. Campaign and Free Roam reward records stay separate.

## Assets and scope

The inspectable Raven preview uses the existing Grab3D CC0 rig and credited animation pipeline. The signs, map symbols, and interface changes are original project work. Existing district and machine assets retain their [license notices](../assets/Prototype-LICENSE.txt). This phase still uses the established Raven model, enemy roster, and district asset set. Additional playable characters, new rigging and animation passes, broad district art replacement, and bespoke behavior changes for each enemy remain open.

## Verification

The local workflow ran 29 test invocations. The new regression starts in the actual game shell with a fresh save path, chooses the contract from the lobby, walks to the patrol using character physics, verifies an enemy attack, applies Pulse, and defeats the Sentinel with real projectile hits. It checks the exact reward, relaunch persistence, campaign save isolation, close-range Titan spawning, a legacy-format save round trip, purchase limits, map projection, and the touch recovery action. The earlier suites cover the ten campaign levels, weapons, driving, streaming, Survival, and Android input routing.

The three 1,800-tick Mac headless benchmark runs had medians of **1.76 s CPU time** and **418.11 MiB peak memory**. Phase 9B recorded 1.71 s and 417.42 MiB. These values measure the headless process. Mobile and Compatibility launches exited before a frame was captured. No OPPO appeared in ADB. Android FPS, thermal behavior, display quality, touch ergonomics, and the full human ten-minute playthrough remain unverified.

## Mac launch

```sh
godot_bin="$HOME/Documents/Codex/2026-12-14/set-up-my-existing-echocity-folder/tools/Godot-4.7/Godot.app/Contents/MacOS/Godot"
"$godot_bin" --path "$HOME/Desktop/ECHOCITY-GODOT-PROTOTYPE"
```

## Android retest

Keep 0.9.8 installed to test a save-preserving upgrade. With USB debugging authorized, run the following.

```sh
adb="$HOME/Desktop/ECHOCITY/build/android-tools/sdk/platform-tools/adb"
"$adb" devices -l
"$adb" install -r "$HOME/Desktop/ECHO-CITY-v0.9.9.apk"
"$adb" shell am start -n com.namangoyal.echocity.evaluation.phase3i/com.godot.game.GodotAppLauncher
```

1. Verify the existing campaign and unlocks through **Continue Game**. Use **New Game** to create a separate fresh profile for testing.
2. At the lobby, drag Raven, select **Free Roam**, and start. Alternatively open **Missions** and track **Relay Road Patrol**. Check the safehouse area, map route, and in-world marker.
3. Walk north, move and look with separate thumbs, aim and fire, reload, and try Pulse at the crossing. Verify the reward and revisit the patrol after returning to the lobby.
4. Return to a fresh story profile, play or skip the tutorial, and check the completion options. Try Survival and Weapons Range separately, then reopen the campaign.
5. Compare Low, Balanced, and High in the same scene. Turn on diagnostics and capture frame rate, frame duration, and memory for a drive through district seams. Compare rotating and north-up map settings.
