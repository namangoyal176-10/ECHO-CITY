# Phase 9B · Android startup, controls and visual repair

## Changes and root causes

The previous launcher treated any unrecognized game argument as permission to open the exchange directly. This could bypass the menu. Android now always takes the menu route on a cold launch. The ECHO CITY startup card gives way to the existing campaign, level selection, Free Roam, Survival, Armory, Garage, settings and credits. Continue Game opens the existing profile at its next campaign mission. Lifecycle resume keeps the active world. The reported OPPO startup arguments could not be captured because no device was connected.

The fixed inner aspect previously left unused screen space on wider phones. The canvas now expands to the window while preserving its proportions. The minimap uses its own safe-area bounds below the utility buttons. The map remains inside the available landscape area when enlarged. Touch controls have rounded shapes, pictograms, press feedback, adjustable size and opacity, and both vertical and inward position controls. Movement and camera use independent fingers. A short tap now queues a shot even if it ends before the next simulation tick.

Balanced defaults to 90% 3D scale at a 30 FPS cap. Low uses 80% and High uses 100%. Controls and text draw in the full-resolution canvas. Existing sub-75% resolution settings are raised to the preset default. World surface sampling uses anisotropic mipmap filtering, with a modest sharper mip bias. Road and ground tones are lifted and neon emission is reduced. The visible result and stability on the OPPO remain to be checked.

The Kestrel and Bastion remain campaign unlocks at the end of Operation Blackout and Last Dispatch. Free Roam and Vehicle Practice use immediate access. Context prompts name the relevant campaign mission. USE and EXIT follow the same interaction path tested for both vehicles. Android keeps Chase and Close camera views.

## Diagnostics

Enable diagnostics from the paused settings menu. The panel shows engine FPS, last reported frame duration, estimated internal 3D scale and resolution, preset, engine-tracked static memory, loaded chunks, nearby enemies, held touches, aim state, audio pause state, mission and vehicle state. It defaults to off. **Export diagnostics** saves an app-private JSON report and copies its contents to the clipboard on a graphical run. The report contains a bounded game lifecycle event history and gameplay counters. It omits identifiers, save paths, player names and unrestricted system logs.

## Consolidated OPPO retest

Install the signed APK over 0.9.7 with the existing application kept installed. With USB debugging enabled, use:

```sh
adb="$HOME/Desktop/ECHOCITY/build/android-tools/sdk/platform-tools/adb"
"$adb" devices -l
"$adb" install -r "$HOME/Desktop/ECHO-CITY-v0.9.8.apk"
"$adb" shell am start -n com.namangoyal.echocity.evaluation.phase3i/com.godot.game.GodotAppLauncher
```

1. Cold-launch and observe the logo, menu and full landscape width. Check **Continue Game** against your existing mission and rewards. Press Home, return, and lock and unlock the phone during an active session.
2. Compare Low and Balanced during the same street scene. Check character, weapon, lettering, pavement and foliage clarity. Rotate between landscape orientations and confirm clearance at the display cutout. Move the controls inward and upward using Settings and verify **MAP**, **SET**, and minimap separation.
3. In both Free Roam and Vehicle Practice, use each vehicle's entry prompt. Accelerate, steer, brake, change the exterior view and exit. Verify both rider poses. In a pre-unlock campaign save, read the vehicle lock message.
4. In Survival, move, drag the camera and tap or hold fire with separate fingers. Reload, swap, and use Pulse, Shield, Dodge and Echo Vision. Verify damage and rewards. In the campaign verify the Guardian encounter and complete a mission.
5. Enable and export diagnostics after a 10-minute drive through district seams. Record the HUD FPS, any pauses or rendering problems, and the OPPO model and Android version separately. For crash and memory evidence use `adb logcat -d -b crash` and `adb shell dumpsys meminfo com.namangoyal.echocity.evaluation.phase3i`.

## Mac launch

```sh
godot_bin="$HOME/Documents/Codex/2026-12-14/set-up-my-existing-echocity-folder/tools/Godot-4.7/Godot.app/Contents/MacOS/Godot"
"$godot_bin" --path "$HOME/Desktop/ECHOCITY-GODOT-PROTOTYPE"
```

## Results

All 28 local workflow test runs passed. The added regression checked Android launch-argument routing, the actual shell menu, Continue on an existing save fixture, five landscape layouts, the campaign vehicle locks, touch entry and exit for both vehicles in Free Roam and Vehicle Practice, steering, acceleration, handbrake, both exterior views, quick firing, aim, weapon swap and reload, and the diagnostic payload. The existing regressions still exercise the story, enemy encounters, abilities, Survival, pursuit, streaming and saved progression.

Three 1,800-tick headless showcase runs had medians of **1.71 seconds CPU** and **417.42 MiB peak memory**, compared with Phase 9's 1.77 seconds and 416.34 MiB. These figures describe the Mac headless process. The Mobile and Compatibility graphical launches exited before drawing a frame. OPPO FPS, rendered quality, touch ergonomics and thermal performance remain pending.

The Desktop APK matches the signed output byte for byte. Both APK and AAB retain package `com.namangoyal.echocity.evaluation.phase3i`, with version code 22, target API 36 and ARM64 native libraries. APK Signature Scheme v2 and v3 verified, the signer matches 0.9.7, and ZIP and 16 KiB checks passed. The release AAB passed bundletool validation and requires a Play upload key for submission.
