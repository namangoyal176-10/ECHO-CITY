# Step 2 — Native Android

ECHO CITY uses one C++20 game and simulation across Android and macOS. Android loads it as
`libEchoCity.so` through raylib's NDK native app glue. A small Java NativeActivity provides
immersive landscape, safe-area insets, audio focus, and the app-private files directory.

- Package `com.namangoyal.echocity` targets API 36 with API 26 as the minimum.
- Packages contain the `arm64-v8a` ABI and require OpenGL ES 3.0.
- Look, move and action fingers maintain independent ownership by pointer ID.
- The app uses original vector launcher and splash art and declares no runtime permissions.
- Android progress uses the original versioned format and an atomic file replacement in
  the app-private files directory. Graphics and audio preferences use a separate versioned file.
- Focus loss clears touch input, pauses the simulation and commits any pending progress.
  Returning to the game shows Pause so Raven stays still until **Resume**. The audio stream
  pauses on backgrounding or lost audio focus and resumes when both return.
- Medium and High can compile the Echo Vision surface pass as GLSL ES 3.00. High also uses the
  distortion pass. Low still shows the 3D scan rings, outlines and markers. City meshes use
  the existing render batches, spatial queries, cached textures and robot pose cadence.
- Lower-end devices target Low at 30 FPS. The 60 FPS cap and increased render distance depend
  on hardware. FPS caps do not change the 60 Hz fixed simulation step.

## Build and install

Use JDK 17 or 21 and set `ANDROID_HOME` to your installed SDK. The Gradle wrapper pins
8.13 and checks its archive SHA-256. Android Gradle Plugin 8.11.1 pins NDK
28.2.13676358 and CMake 3.31.6 for this project.

```sh
export ANDROID_HOME="$HOME/Library/Android/sdk"
export JAVA_HOME="/Applications/Android Studio.app/Contents/jbr/Contents/Home"
"$ANDROID_HOME/cmdline-tools/latest/bin/sdkmanager" --licenses
"$ANDROID_HOME/cmdline-tools/latest/bin/sdkmanager" \
  'platform-tools' 'platforms;android-36' 'build-tools;35.0.0' 'ndk;28.2.13676358' 'cmake;3.31.6'

cd /Users/namangoyal/Desktop/ECHOCITY
./android/gradlew -p android :app:assembleDebug :app:bundleRelease
"$ANDROID_HOME/platform-tools/adb" devices -l
"$ANDROID_HOME/platform-tools/adb" install -r android/app/build/outputs/apk/debug/app-debug.apk
"$ANDROID_HOME/platform-tools/adb" shell am start -n com.namangoyal.echocity/.EchoActivity
```

On a phone, enable Developer Options and USB debugging, then accept the phone's debugging
prompt. Alternatively transfer the debug APK to the phone, open it with Files, and allow
installation from that source if Android prompts. Tap **ECHO CITY** to launch. The release
bundle is `android/app/build/outputs/bundle/release/app-release.aab`.

## Controls

| Control | Action |
| --- | --- |
| Left stick and right-side swipe | Move and rotate the camera, including at the same time |
| RUN and CROUCH | Hold with the movement stick to sprint or crouch |
| JUMP and USE | Tap to jump or interact with the item shown near Raven |
| ECHO and VIEW | Scan or switch first- and third-person views |
| KIT and MAP | Open inventory or the expanded map. Inventory has medkit and energy-cell buttons |
| II or Android Back | Open Pause. Resume, restart the active checkpoint, quit, or open Controls or Settings |
| Settings | Quality, FPS target, render distance, resolution, brightness, effects, camera sensitivity, button opacity, rain and audio |

Settings volume buttons cycle in 20-point increments. The hardware volume buttons control
the Android music stream. Changes persist on restart.

## Desktop and device checks

- Verify fresh startup, then move and look using two fingers. Tap Jump or Echo with a third touch.
- Open an interior with **USE**, and follow the mission HUD to interact with an objective and save
  at a checkpoint. Return to the Android launcher, then open ECHO CITY and verify the Pause screen.
- Change graphics and audio settings, quit, and relaunch. Confirm the settings, inventory and
  checkpoint reload. Open another media app to check audio interruption and return.
- Test the same Echo Vision scene at Low and High. Compare FPS with both caps in a crowded
  street and an interior. The debug build logs averaged render-loop samples under `ECHO_PERF`
  after 180 gameplay frames. Check whether samples include exploration or a fight before comparing.

macOS keeps its existing release preset and launch command.

```sh
cmake --preset release
cmake --build --preset release --parallel 5
ctest --preset release -LE 'gpu|bench' --output-on-failure
ctest --preset release -L bench --output-on-failure
./build/release/games/echocity/EchoCity
```

## Future upload signing

The debug APK uses Android debug signing. The generated release AAB is unsigned. Keep an
upload keystore outside the repository and protect its credentials through your local
secrets store or CI. With an existing upload key, sign a copy with the JDK's `jarsigner`
and verify it before any future upload. The commands prompt for credentials.

```sh
cp android/app/build/outputs/bundle/release/app-release.aab ./build/echocity-upload.aab
jarsigner -keystore /path/to/upload.jks ./build/echocity-upload.aab upload-key-alias
jarsigner -verify ./build/echocity-upload.aab
```

## Validation on this Mac

- The Android build produced the debug APK and an unsigned release AAB. Package inspection
  found the ARM64 shared library, the Android manifest and license notices in both.
  The APK passed Android debug-signature verification and ZIP alignment for 16 KiB pages.
  The ELF load segments in both packages also passed 16 KiB alignment checks.
- An offscreen SwiftShader OpenGL ES 3.0 context compiled and linked both GLSL ES 3.00 shader
  programs. A framebuffer readback measured the cyan crest at RGB (42, 120, 128) and the distant
  comparison pixel at (46, 47, 47). This exercises the shader programs separately from the game.
- Android Emulator 37.3.10 exited with status 132 before booting the API 35 ARM64 guest in
  both host and software graphics modes. ADB listed no connected devices. On-device launch,
  touch, lifecycle, audio, and frame-rate measurements remain to be verified on a phone or
  a working AVD.
- The native macOS Release build passed all 29 CI-filtered tests and the separate physics
  benchmark. The mobile test suite passed 316 assertions across five cases. The earlier
  Step 1H hosted job was canceled before GitHub assigned a macOS ARM64 runner.
