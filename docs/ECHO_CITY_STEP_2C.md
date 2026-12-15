# Step 2C — Android stabilization

The Android 0.2.1 package uses version code 2 and keeps `com.namangoyal.echocity`.
The repair keeps the shared fixed-step C++ simulation and the three existing missions.

## Defect investigation

A touch tap could occur entirely between Android render frames. The Activity's native input
queue delivered both edges, while the game only read the last raylib contact snapshot. The
pinned raylib patch now forwards ordered snapshots by pointer ID. The game keeps short action
presses until the next simulation tick, discards them on cancellation, and clears contacts on
focus loss. Movement and look use separate captured fingers. The Controls page explains
simultaneous actions.

The existing coordinate system already moved on X/Z and used Y for gravity. Step 2C verifies
the mappings at four cardinal camera yaw angles, normalizes diagonals, retains analog magnitude,
and rotates the avatar toward its actual motion. On Android, the follow camera responds faster to
swipes, has adjustable sensitivity and uses the short collision-aware boom underground. Restart
checkpoint invokes the existing recovery path without resetting missions or inventory.

The original raylib Android path could proceed after EGL startup failed or silently retain an
unbound surface after an EGL reattach failure. It now reports failures and exits the Activity so
the next launch can create a fresh context. Routine surface detach and recreation continue to
reuse the existing context. The native lifecycle clears input, pauses gameplay and flushes dirty
progress. A recreated context after driver loss requires an activity relaunch.

The mobile low preset used a dark grade and the native framebuffer at full device resolution.
The new settings include three brightness, opacity and sensitivity levels, independent effects
quality, and 65%, 82% or 100% scene resolution while leaving the HUD at screen resolution.
The default stays Low at 30 FPS. Low-detail small meshes reuse one fog calculation per mesh.
The renderer retains collision-aware camera framing, culling, shared meshes and the GLSL ES
surface and distortion shaders. If a render target fails to allocate it draws directly.
If an Echo shader is unavailable, the 3D pulse, geometry edges and typed markers remain.

A short USE or ECHO tap could be lost through the same input path. USE now also reports when
nothing reachable was found. The mobile map adds markers for active cards, data, Relay,
Rainline entry and checkpoint delivery. Existing access restrictions and save formats remain.
The mobile settings loader reads both versions of the settings file and writes the latest format.

Audio focus now handles delayed grants and resume with existing focus. Startup preserves the saved mute setting. The mixer reduces its
stream refill size from 4,096 to 2,048 frames at 22,050 Hz, clears pending one-shot effects when
interrupted, and compresses simultaneous peaks above 0.72. An unavailable playback stream is
logged and shown in diagnostics.

## Status of reported issues

| Report | Source findings and change | Verification status |
| --- | --- | --- |
| Crashes and freezes | Guarded EGL initialization and reattach, bounded Android key queue and touch indices, and explicit contact cleanup | Fixed but awaiting device verification |
| Difficult camera | Adjustable swipe sensitivity, faster mobile follow, short underground boom, obstruction tests | Fixed and verified by automated tests for camera geometry, with device feel pending |
| Movement felt two-dimensional | Verified horizontal camera-relative yaw and analog/diagonal mapping. Added movement-facing avatar and a jump-while-turning test | Fixed and verified by automated tests |
| Dark graphics | Brighter default lighting, adjustable brightness, lower-resolution scene option and full-resolution HUD | Fixed but awaiting device verification |
| Lag | Added configurable render scale and effects, bounded low-detail fog work and debug frame telemetry. GPU and thermal bottlenecks require device measurements | Unresolved for sustained OPPO performance |
| Touch overlap or dropped buttons | Enlarged and spaced controls, bounded safe area, captured pointer IDs, ordered short taps and cancellation, adjustable opacity | Fixed and verified by automated tests for layout and mapping, with device ergonomics pending |
| Missing or distorted sound | Focus recovery, smaller refills, interruption flushing and peak compression. The cause of OPPO playback failure requires device evidence | Fixed but awaiting device verification |
| Building entry | Shared USE command now catches quick taps and reports misses. Existing real-world building, stairs, basement and lift tests retained | Fixed and verified by automated tests for gameplay routes, with phone traversal pending |
| Robot behavior | Nearby AI remains fixed-tick. Existing tests exercise live roster, patrol routing, sight, noise, pursuit, cooldown and damage. The handset-specific symptom has no confirmed cause | Unresolved on the OPPO |
| Echo Vision | Short taps reach the shared ability. Low effects retain outlines and icon markers, with energy, cooldown and hidden-route regressions covered | Fixed and verified by automated tests for ability and mission state, with phone visuals pending |
| Missions | Added navigation markers and repaired action delivery. Existing mission progression, authorization and save logic remain | Fixed and verified by automated tests for mission logic, with full phone playthroughs pending |
| Movement collision | Retained swept collision, gravity, stair and lift traversal. Added manual checkpoint recovery for blocked play | Fixed and verified by automated tests for known geometry, with any device-specific cases pending |

## Physical-device diagnostics

Enable Developer Options on the OPPO by tapping the build or version number seven times in
About device. In Settings, search for **USB debugging**, enable it, connect the phone by USB,
and accept the debugging prompt while the phone is unlocked. On your Mac run:

```sh
cd /Users/namangoyal/Desktop/ECHOCITY
ADB=./build/android-tools/sdk/platform-tools/adb
"$ADB" devices -l
"$ADB" install -r android/app/build/outputs/apk/debug/app-debug.apk
"$ADB" shell am start -n com.namangoyal.echocity/.EchoActivity
```

This is an in-place update when the package's signing certificate matches. If Android reports a
signature conflict, retain the installed copy and its data until the signing mismatch is resolved.

In the debug build, tap **Pause**, then **Toggle diagnostics**. The overlay shows FPS, frame time,
player position, camera angles, joystick values, pointer IDs, nearby active robots, mission stages,
graphics preset and stream status. This also writes the phone model, Android API, GPU and GL version
to local logcat. Use the following to collect app log messages and the filtered crash buffer.
Share only the relevant output after reviewing it. The game sends no diagnostic data.

```sh
"$ADB" logcat -d -t 300 -s EchoCity:I
"$ADB" logcat -d -b crash | rg -A 25 -B 3 'com\.namangoyal\.echocity|libEchoCity\.so'
```

Use the Controls page to test simultaneous movement, camera and action presses. Test Home and return,
screen lock and unlock, entering and leaving each building, changing elevators, activating Echo at
Rainline, and returning all three mission items. Compare the 30 and 60 FPS modes over sustained play
while checking the frame-time display and `ECHO_PERF` samples from the debug build.

## Build and test results

- macOS arm64 Release passed all 29 CI-filtered tests and the separate physics benchmark.
  The optimized AddressSanitizer/UndefinedBehaviorSanitizer build passed all eight 3D test
  targets, including both smoke runs. An earlier unoptimized sanitizer build timed out during
  the two smoke tests. The upstream platformer bot still reached its goal with its expected hash.
- Gradle built the debug APK and the unsigned release AAB. Both contain ARM64 ELF load segments
  aligned to 16 KiB. The APK passed signature and ZIP alignment verification. Its debug signing
  certificate matches the Step 2 APK. The native Android entry point and touch callback are
  present in the packaged shared library.
- The two GLSL ES 3.00 programs compiled and linked in an offscreen SwiftShader ES 3.0 context.
  Framebuffer readback showed a cyan crest at RGB (42, 120, 128) and a distant pixel at
  (46, 47, 47). This is separate from validation of the full game renderer on the OPPO.
- The Step 2 GitHub macOS runner was canceled, and its Android build was rate-limited by
  Maven Central before compilation. Step 2C points the hosted Android job to Google's Maven
  Central mirror and keeps the existing package and macOS test checks.

| macOS diagnostic, median seconds per 1.2 million fixed ticks | Step 2 | Step 2C |
| --- | ---: | ---: |
| Exploration, simulation only | 0.364 | 0.356 |
| Exploration, simulation and poses | 1.296 | 1.314 |
| Active pursuit and robot poses | 2.148 | 2.149 |

The medians are from five headless runs per workload. The pursuit harness recorded 960,000
pursued ticks on each run. The differences were small. Phone FPS, frame pacing, memory
and thermal performance require an authorized OPPO connection.
