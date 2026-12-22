# Phase 9 · Android stability and controls

## Compatibility and delivery

Both 0.9.7 artifacts use package `com.namangoyal.echocity.evaluation.phase3i`, version code 21, ARM64, minimum API 24 and target API 36. The signed testing APK uses the same certificate as 0.9.6. The unsigned AAB uses the Godot release template and is staged for a Play upload key. Release distribution to existing sideload testers needs a signing continuity decision in Play Console.

Google's current phone submission policy requires target API 36. Native-code builds also need 16 KiB page-size compatibility. The bundle declares `PAGE_ALIGNMENT_16K`. API-level and alignment checks cover the artifacts. Play review and physical-device testing remain separate. [Google Play target API requirements](https://support.google.com/googleplay/android-developer/answer/11926878?hl=en-US) · [Android 16 KiB requirements](https://developer.android.com/guide/practices/page-sizes) · [Android App Bundle tools](https://developer.android.com/tools/bundletool)

## Changes

- The touch HUD owns each finger from press through release or cancellation. Movement, right-side look, held fire and other actions can run together. Contextual actions are hidden when unavailable. Button size, opacity and vertical placement are adjustable. Android back opens the in-game settings or the menu quit prompt.
- Driving changes the layout to steering, throttle, brake/reverse, handbrake, exit and view controls. Chase and Close are available on Android. Cockpit stays available on desktop while physical-device cabin visibility remains pending.
- Low defaults to 30 FPS and reduced 3D resolution. Settings offer 30 or 60 FPS, render scale, distance, shadows, vegetation and effects. The 3D scale leaves UI at its own resolution. Existing tree trunk collision and streaming remain independent of detail. Nearby robots retain normal gameplay, while distant district patrol animation is suspended on mobile. ETC2/ASTC imports and rendering-driver fallback remain enabled. [Godot renderer behavior](https://docs.godotengine.org/en/stable/tutorials/rendering/renderers.html)
- Backgrounding or losing focus clears held input, pauses the game and long audio loops, stops stale short effects, and checkpoints the profile. Simulation resumes only when the application is foregrounded and focused. The save writer flushes a separate file before replacement. It preserves the previous valid save as a recovery copy.
- The release path uses the existing logo as a themed Android icon. The packaging helper restores the icon entry that Godot's non-Gradle exporter leaves out, then builds and validates the release bundle with AAPT2 and bundletool.

## Install the signed update

Keep the existing app installed. In Terminal on the Mac:

```sh
sdk="$HOME/Desktop/ECHOCITY/build/android-tools/sdk"
out="$HOME/Documents/Codex/2026-12-14/set-up-my-existing-echocity-folder/outputs"
"$sdk/platform-tools/adb" devices -l
"$sdk/platform-tools/adb" install -r "$out/ECHO-CITY-Godot-Phase-9-0.9.7-arm64.apk"
"$sdk/platform-tools/adb" shell am start -n com.namangoyal.echocity.evaluation.phase3i/com.godot.game.GodotAppLauncher
```

If install reports a signing mismatch, keep the installed app and record the exact ADB error with the installed build information.

## Build and validate

Use Godot 4.7 with matching Android export templates, the configured Android SDK and JDK, Python 3, and bundletool 1.18.3. The testing APK uses the previous evaluation signing key. Choose a separate output path for the Play candidate.

```sh
project="$HOME/Desktop/ECHOCITY-GODOT-PROTOTYPE"
godot_bin="$HOME/Documents/Codex/2026-12-14/set-up-my-existing-echocity-folder/tools/Godot-4.7/Godot.app/Contents/MacOS/Godot"
sdk="$HOME/Desktop/ECHOCITY/build/android-tools/sdk"
"$godot_bin" --headless --editor --path "$project" --import
"$godot_bin" --headless --editor --path "$project" --export-release "Android Release Bundle Base" /tmp/echo-release-base.apk
python3 "$project/tools/android_bundle.py" /tmp/echo-release-base.apk /tmp/echo-release.aab \
  --aapt2 "$sdk/build-tools/35.0.0/aapt2" --bundletool /path/to/bundletool-all-1.18.3.jar
"$sdk/build-tools/35.0.0/apksigner" sign --ks /path/to/existing-evaluation.keystore \
  --out /tmp/echo-upgrade.apk /tmp/echo-release-base.apk
"$sdk/build-tools/35.0.0/zipalign" -c -P 16 4 /tmp/echo-upgrade.apk
"$sdk/build-tools/35.0.0/apksigner" verify --verbose --print-certs /tmp/echo-upgrade.apk
```

## One physical-device pass

1. **Upgrade and restore.** Record the OPPO model, Android version and existing campaign checkpoint. Install over 0.9.6 and verify rank, visible loadout, settings and saved vehicle state. Cold-launch twice. Cross an autosave boundary, lock the screen and resume. Repeat with Home and an audio interruption while firing and while driving. Check for stuck fingers, silent loops, timer jumps and black screens.
2. **Touch and UI.** Move, drag the camera and fire with three fingers, then release each independently. Try aim assist at zero and at a moderate setting. Test jump, sprint, reload, swap, interaction, Pulse, Shield, Dodge and Scan. Open the map and pause settings while touching other controls. Check the command text and buttons near the device cutout, and change size, position and opacity.
3. **Driving and combat.** Drive both vehicles through Meridian, Freightworks and across Floodline. Test throttle, brake/reverse, handbrake, steering, exterior camera switching and exit. Fight Sentinel and Watcher in campaign, Stalker and Titan in Survival or Free Roam, then verify Guardian warnings, damage, rewards and mission completion.
4. **Sustained run.** Spend 10–15 minutes in Free Roam on Low at 30 FPS. Record the HUD FPS and any visible hitching at each district seam. Repeat a short route at 60 FPS. Capture `adb shell dumpsys meminfo com.namangoyal.echocity.evaluation.phase3i` and `adb logcat -d -b crash` after the run. Note which graphics preset, frame cap and temperature apply to each reading.

## Verification and limits

The 27 local workflow test runs passed. The added regression injects concurrent touches into the real input handlers, tests the driving controls, checks button layout inside several safe rectangles, simulates Android pause/focus/resume notifications, and verifies profile recovery and graphics settings. The existing suite covers ten missions, combat, Survival, routing, world streaming, both vehicles, cockpit and district activities.

The 1,800-tick headless showcase benchmark took a median **1.77 s CPU and 416.34 MiB peak memory**, over three runs. Phase 8D recorded 1.70 s and 414.77 MiB on the same Mac. These are headless process figures. ADB listed zero devices and the local Mac renderer launches exited before drawing a frame. Android FPS, GPU time, audible playback, thermal behavior and stability on specific OPPO models still require the physical pass.

Launch on Mac:

```sh
godot_bin="$HOME/Documents/Codex/2026-12-14/set-up-my-existing-echocity-folder/tools/Godot-4.7/Godot.app/Contents/MacOS/Godot"
"$godot_bin" --path "$HOME/Desktop/ECHOCITY-GODOT-PROTOTYPE"
```
