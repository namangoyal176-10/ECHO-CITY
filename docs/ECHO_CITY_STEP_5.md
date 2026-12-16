# ECHO CITY 0.5.0 — Above the Silence

## Play on macOS

```sh
cd /Users/namangoyal/Desktop/ECHOCITY
cmake --preset release
cmake --build --preset release --parallel 5
./build/release/games/echocity/EchoCity
```

To start at the communications building with temporary progress, launch
`./build/release/games/echocity/EchoCity --relay-drill`. Start the game normally to
keep the new mission and suit upgrades in the campaign save.

## Controls

| Action | macOS | Android |
| --- | --- | --- |
| Move and look | WASD and mouse | Left stick and right swipe |
| Sprint, jump, crouch | Hold Shift, Space, hold C | Run, Jump, Crouch |
| Interact or start a vault or ladder | E | Use |
| Pull up or release a ledge | E or Space, C to release | Use or Jump, Crouch to release |
| Controlled landing | Hold C before contact | Hold Crouch before contact |
| Dodge | Ctrl and a movement key, or Ctrl to dodge forward | Equip Dodge and tap its button while steering |
| Slide | X while sprinting | Equip Slide and tap its button while sprinting |
| Shield | G after unlocking | Equip Shield and tap its button |
| Open suit menu | P, then 1–6 | Kit → Suit Upgrades |
| Relay circuit | 1–4 correspond to Ring, Cross, Tri, Grid | Tap the symbol buttons |
| Close or pause | Escape | Close, Pause, or system Back |
| Echo Vision and camera view | Q and V | Echo and View |
| Journal, map and wardrobe | L, N and F3 | Pause → Mission Log, Map, Pause → Raven Kit |

The [README control table](../README.md#launch-echo-city-on-macos) includes graphics,
audio, inventory and debug bindings.

## Route walkthrough

1. Track **Above the Silence** in the journal. At Signal Heights, read the restricted
   dispatch at the foot of the communications gantry.
2. Face the amber maintenance ladder, select **Use**, and inspect the mast on
   the first roof. Run toward the painted edge and jump to the northern gantry.
3. Use the roof equipment as cover. The rooftop camera warns Raven and can deny
   or interrupt its console connection. Approach the console on the east side.
4. Memorize the displayed symbols and repeat them in order. The two optional
   field terminals provide easier and harder sequences. A failed attempt can
   be restarted at the console. The main circuit shuts down the camera, powers
   the service lift and archive lamp, and jams the local Watcher for 18 seconds.
5. From the roof, scan the east wall with Echo Vision, open the newly discovered
   archive and take the NEXUS transmission. The hard circuit inside offers a
   spare energy cell and a credit.
6. Return to a checkpoint and use it to upload the transmission. After unlocking
   an upgrade, verify that it stays equipped or installed after restarting the game.

For graphical acceptance, exercise the roof gap, both ladder directions, a vault,
a ledge release, and a dodge into a solid wall. Check first-person and third-person
cameras during a sprint slide, then trigger the shield and compare a robot hit with
and without it. On Android, keep the stick and camera under separate fingers when
tapping the ability button. Confirm the circuit stays readable at the chosen HUD
scale, listen for suit and hacking cues, and watch for audio stutter or frame pacing.

## Implementation

- `operations.cpp` owns parkour state, tunable suit abilities and the symbol circuit.
  Guided traversal uses swept character bounds with clearance and landing checks.
  Slide and dodge use the ordinary fixed-tick collision resolver, with stepping
  disabled during their boost. A crouched landing reduces fall damage.
- `city.cpp`, `interiors.cpp` and `journal.cpp` connect authored obstacles, the
  relay route, lift, doors, surveillance and upgrade rewards. The v5 progress
  format preserves historical readers for v1–v4. Rewards are granted once.
  V5 saves require a Step 5 or newer executable.
- The shield starts at 3.2 seconds, costs 24 energy and has an 11-second cooldown.
  Level one takes 38% of incoming damage and level two takes 25% for four seconds.
  Dodge and slide start unlocked. The three passive Echo upgrades change range,
  energy and detection duration while keeping noise and cooldown behavior.
- `raven.cpp` and `tools/author_raven.py` add climb, vault, slide, dodge, hack,
  shield, ledge and rooftop landing clips to Raven’s original embedded GLB.
  Stationary poses refresh at 15 Hz and moving poses keep their quality-based
  rates. Deformed triangles go directly into the renderer’s mesh storage.
- The kit and circuit screens use the existing touch mapper and safe-area layout.
  Echo shows the awareness of scanned enemies. Low, Medium and High remain
  available. Shield geometry is three wire rings, and city additions reuse
  existing materials, textures and meshes.
- The new sound cues are original procedural synthesizer recipes in
  `soundscape.cpp`. All geometry, clips and sounds in this step are generated
  within the repository. Upstream license notices continue to ship in Android
  packages.

## Verification and performance

The native macOS Release build passed 32 of 32 headless CTests, including the
original 2D examples, and the separate physics benchmark. The world test climbs
the authored ladder in both directions, jumps the real roof gap, checks console
selection and archive clearance, crosses the opened door, exits the powered
lift at the roof, and verifies the checkpoint reward. The first heavily loaded
run tripped an upstream asset timing assertion. It passed on the final run.
All 11 focused 3D tests passed under ASan/UBSan. LeakSanitizer is unavailable
in this macOS toolchain.

Seven paired runs per workload used 24,000 fixed ticks on the same Mac. Each
binary warmed up once. Values are median process CPU time and peak resident
memory. The pose workload includes simulation, camera and Raven CPU pose
processing on the same smoke-test route. This route does not measure GPU FPS.

| Headless metric | Step 4 (`6a19c7f`) | Step 5 |
| --- | ---: | ---: |
| Simulation CPU time | 0.06730 s | 0.06524 s |
| Simulation, camera and pose CPU time | 0.54315 s | 0.24567 s |
| Pose-workload peak RSS | 10.58 MiB | 10.16 MiB |

The Android debug APK and unsigned release bundle use package
`com.namangoyal.echocity`, version code 7, min SDK 26 and target SDK 36. The APK
has the same signer as the local Step 4 debug APK. Both packages carry the
license notices and a 16 KiB-aligned ARM64 shared library.

```sh
adb install -r android/app/build/outputs/apk/debug/app-debug.apk
adb shell am start -n com.namangoyal.echocity/.EchoActivity
```

Use this update command only for an installed copy with the same signing
certificate. A signing conflict will reject the update and leave the
installed copy and its progress in place.

## Known limits

Parkour supports authored ladders and static obstacle geometry. Hands and feet
use authored skeletal clips without inverse kinematics. Temporary circuit
sessions, cooldowns and the Watcher jam reset on restart. The Android package
targets ARM64 devices. The interactive macOS launch and both GPU-labeled
CTest entries timed out in GLFW window initialization. Android installation
and physical-device gameplay remain unverified. The prior
[Android device checklist](ECHO_CITY_STEP_2E.md) still applies.
