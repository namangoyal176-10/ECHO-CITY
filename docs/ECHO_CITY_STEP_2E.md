# Step 2E — Android gameplay repair

The application remains native C++ and raylib on Android and macOS. Android 0.2.2 uses
version code 3 and the existing `com.namangoyal.echocity` ID. The existing action-button
artwork, labels, colors and layout remain the basis of the play HUD. The new controls
appear in Settings and Controls.

## Findings and fixes

| Reported issue | Confirmed source finding and repair | Verification |
| --- | --- | --- |
| Crash, freeze, or lost progress | Android performed atomic writes and filesystem syncs from gameplay and settings callbacks. A single worker now writes independent, coalesced progress and settings snapshots. It retains the previous valid snapshot, bounds reads, preserves a corrupt primary and reports storage errors. Reads on the worker bypass raylib's APK asset shim. | Save ordering, fallback and malformed-file handling covered on the host. The cause of the reported OPPO crashes and a 20-minute stability run remain unresolved. |
| Missed, delayed, or stuck actions | The UI waited for every finger to lift after a screen change. A new finger is now accepted while contacts from the old screen stay suppressed until released. Consecutive motion snapshots with the same IDs are coalesced without replacing the first down snapshot. Cancellation clears pending gameplay edges. | Fixed and verified only through automated tests for quick taps, cancellation, per-finger release and simultaneous movement, look, jump, crouch and Echo input. |
| Difficult camera | Horizontal and vertical gains can now be set independently. Vertical inversion, follow response, third-person distance and a joystick dead zone can also be adjusted. A burst of queued swipe movement has a bounded per-frame delta. Direction and fixed-step collision logic remain shared. | Implemented but awaiting physical-device verification of feel. Existing host movement, camera, jump and collision tests are retained. |
| Darkness and hidden obstacles | Low dropped some solid props along with cosmetic detail, so furniture could block Raven without being visible. Physical props and interactive meshes now remain visible, and Android's ambient floor is brighter. | Implemented but awaiting physical-device verification of brightness and appearance. Both GLSL ES programs compiled in an offscreen ES 3.0 context. |
| Lag or low FPS | Save writes leave the game loop, repeated motion snapshots are coalesced, and unchanged world-light phases skip redundant component work. Low/Medium/High, 30/60 targets, range, resolution and effects remain available. Debug samples now include mean FPS, frame-time percentiles, CPU render time, mesh count and triangle count. | Android frame pacing, GPU timing, memory and thermal behavior remain unresolved on the OPPO. |
| Missing or distorted audio | Raylib can enlarge its audio buffer to match the output period, while the mixer previously filled a fixed smaller block and raylib padded the rest with silence. The mixer now fills the actual block, primes both halves on start/resume and offers an Echo-tone audio test in Settings. | Implemented but awaiting physical-device verification of audible playback, interruptions and underruns. |
| Unable to enter buildings | The closest panel could lose its interaction radius when a direction penalty was applied. Reachability now has its own radius and unobstructed path check, with facing used for ranking. Doors acknowledge motion and existing clearance rules still apply. | Fixed and verified only through automated tests for authored entrances, steps, lifts, a physically blocking practice door, and a full practice delivery. |
| Echo Vision failures | Quick-press delivery benefits from the pointer fix. Rainline route discovery now uses an actual reached scan hit on the underground level, without the additional invisible X/Z rectangle. Energy, cooldown, pulse and fallback geometry remain shared. | Fixed and verified only through automated tests for energy/cooldown and the real Rainline reveal smoke. OPPO visuals and sound remain pending. |
| Missions not working | Shared interactions, preserved objective progression, actionable lock states, and atomic persistence are exercised on the host. The Android HUD names the Touch ECHO action where required. | Fixed and verified only through automated tests for the existing mission rules. Full phone completion remains pending. |
| Enemy robots | Campaign uses the same fixed-tick crew and spatial query. The isolated range instantiates the existing Helix Sentinel for reproducible stealth and scan checks. | Patrol, perception, pursuit, damage and recovery regressions are covered on the host. The OPPO result is unresolved. |

## Controls, tutorial and test range

In **Pause → Settings → Camera**, use LOOK, PITCH, INVERT, FOLLOW, DISTANCE and DEAD ZONE.
The existing movement stick and action buttons keep their established appearance. **Audio Test**
plays the existing Echo activation tone at the current Master/SFX settings.

In **Pause → Controls**, choose **Start Tutorial**. It advances only after the corresponding
action is observed. It is optional and **Skip Tutorial** dismisses it. Start again from Controls
to replay it. The practice range is the quickest place to finish the door, pickup, scan and
stealth steps. Enter the accessible Helix door before collecting the practice card if following
the tutorial in order.

The debug APK has an isolated practice range with an open yard, a ramp and steps, Helix stairs
and lift, the Helix Sentinel, a checkpoint, and an access card and locked module archive. The
practice objective is to collect the card near the checkpoint, open the archive and deliver
the module to the checkpoint. Reloading the range resets the fixtures and objective.
The range does not load or write campaign progress. Settings continue to persist normally.

Quit the current app normally before launching the debug practice session. Then use:

```sh
cd /Users/namangoyal/Desktop/ECHOCITY
ADB=./build/android-tools/sdk/platform-tools/adb
"$ADB" shell am start -n com.namangoyal.echocity/.EchoActivity --ez practice true
```

Quit and start the app normally without the extra to return to the campaign. For desktop
development, `./build/release/games/echocity/EchoCity --practice` opens the same range.
Pause → Toggle diagnostics in a debug build displays pointer IDs, action edges, camera and
player state, nearby enemies, audio status, version and Git revision. `ECHO_PERF` records
software timing and geometry counts locally. It does not measure GPU time or send any data.

## Install and verify on the OPPO

Enable USB debugging, connect a USB data cable, unlock the phone, and accept the debugging prompt.
Install the updated debug APK in place so Android retains the existing private data.

```sh
cd /Users/namangoyal/Desktop/ECHOCITY
ADB=./build/android-tools/sdk/platform-tools/adb
"$ADB" devices -l
"$ADB" install -r android/app/build/outputs/apk/debug/app-debug.apk
"$ADB" shell am start -n com.namangoyal.echocity/.EchoActivity
```

If Android reports a signature mismatch, retain the old installation and its data. The
release AAB is `android/app/build/outputs/bundle/release/app-release.aab` and requires upload signing.

1. In practice, move through all headings and rotate while moving, jumping, crouching and
   sprinting. Tap USE and ECHO while holding the stick or moving the camera. Release each
   finger separately. Confirm immediate button feedback and no residual input.
2. Open and close a door, use stairs, ramp and lift, recover the practice module and deliver it.
   Scan an item and the Sentinel. Listen for the audio test, steps, door, robot and scan.
3. Return to the campaign. Use the map, enter and exit buildings, advance each mission and
   confirm the saved checkpoint and inventory survive quit and relaunch.
4. Start with Low/30, compare brightness and resolution settings, then test 60 FPS where
   supported. Run at least 20 minutes, including pause/resume, Home and screen lock/unlock.
   If a crash or freeze occurs, note the action and collect the relevant lines from:
   `"$ADB" logcat -d -s EchoCity:I` or the app-specific entries in `"$ADB" logcat -d -b crash`.

ADB listed no OPPO during this run. No app installation, phone log collection, audible playback,
physical FPS sample or continuous stability claim was possible.

## Build and regression results

- macOS Release built successfully. The CI-equivalent CTest selection passed 29 of 29 tests,
  including the original engine, 2D examples, Echo City smoke tests and the focused suites.
  The separate physics benchmark passed.
- The macOS ASan/UBSan RelWithDebInfo build passed all eight 3D tests. The offscreen GLES 3.0
  check compiled and linked the city and Echo shaders and read back rendered pixels.
- The local Android build used API 36, NDK 28.2.13676358 and CMake 3.31.6. It produced an
  ARM64 debug APK and an unsigned release app bundle. The signed local debug APK is the
  package intended for an in-place update of the locally signed Step 2C build.
- Host performance samples used 1.2 million simulation ticks per run, one warm-up and
  five timed runs. Step 2E medians were 0.376 s for simulation, 1.408 s with camera and
  poses, and 2.242 s for the crew workload with 960,000 pursued ticks. The previous
  Step 2C samples were 0.356 s, 1.314 s and 2.149 s respectively. These are desktop
  CPU timings. Phone FPS, GPU time, memory, audio and long-run stability are pending.
