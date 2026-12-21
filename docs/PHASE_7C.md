# ECHO CITY · Phase 7C · Enemy combat and Bastion cabin

## What failed in 0.9.1

The Meridian Sentinel's patrol rectangle doubled as a detection leash. The rectangle started at x=5.7 m while the main street was centered at x=3.25 m. Reproducing the encounter from the street gave the robot clear line of sight and zero attacks. Raven stayed at 100 integrity. In the same fixture after the repair, the target qualified and a connecting shot took Raven to 83. The local Awakening guard was disabled as intended, while streamed district guards still spawned during that level.

Raven's bones were already attached to the SUV suspension and aligned to the seat marker. The Mint source used a single opaque chassis surface, including the baked windshield, side and rear windows. That material concealed the rider.

## Changes

- Meridian and Lantern preserve their patrol routes and engage across the actual approach lanes. The Awakening suppresses combat spawns across its streamed traversal. Free Roam and Enemy Practice use live combat.
- Sentinel can close for a melee strike when Raven is near during cooldown. Watcher steps laterally between shots. Ranged windups track early, then lock visibly for the final 0.34 seconds. Solid cover, Suit Pulse, Shield, Dodge and difficulty settings still affect the fight. The existing Quaternius robot shells received refreshed finishes and lightweight spark feedback. Guardian retains its three phases and licensed shell.
- The Bastion separates geometric front, side and rear panes from the opaque chassis. The selected panes use blending and light tint. The doors and body remain opaque. The cabin adds two seats, a floor, door liners, a dashboard, a steering wheel with spokes, a live speed and direction display, and an interior lamp.
- The wheel rotates on its tilted axis. Raven uses the same pelvis and limb contacts with a restrained head turn and response to acceleration and braking. The motorcycle retains its existing pose and control layout.
- **V** while mounted switches the camera. The Bastion has Chase, Close, and Cockpit. Press **CAM** on Android. Both exterior views use the collision-shortened spring arm. The cockpit cuts to a chassis-relative eye point rather than blending through the roof. On foot, **V** remains Dodge.

## Verification and performance

All **22** local headless scenarios passed, covering the ten missions, Guardian, all three weapons, the repaired world routes, streamed combat, both vehicle rigs and saves. The Phase 7C scenario verifies the real Meridian guard, tutorial suppression, player and enemy damage, separate glass and opaque chassis sightlines, seat alignment, steering contact, the dashboard value, three cameras, and dismount from Cockpit. Headless mesh intersection tests check representative sightlines through the windshield and driver-side window and confirm that the lower opaque door blocks a lower ray. They do not establish the rendered look.

The median of three repeat runs per revision on the same Mac and Godot binary:

| Headless workload | Phase 7B CPU / peak process memory | Phase 7C CPU / peak process memory |
| --- | --- | --- |
| 1,800-tick showcase benchmark | 1.75 s / 399.09 MiB | 1.78 s / 401.20 MiB |
| Motorcycle and SUV rider regression | 1.17 s / 378.92 MiB | 1.18 s / 380.78 MiB |

The timings are small headless samples. The Mobile and Compatibility graphical launches aborted before a frame, so there are no in-game cabin screenshots or rendered FPS measurements from this session. A physical Android test remains outstanding. The signed **0.9.2** arm64 APK uses version code 16, the 0.9.1 application ID, and the same signing certificate. Signature and 16 KiB alignment checks passed.

## Mac launch and manual review

```sh
"$HOME/Documents/Codex/2026-12-14/set-up-my-existing-echocity-folder/tools/Godot-4.7/Godot.app/Contents/MacOS/Godot" \
  --path "$HOME/Desktop/ECHOCITY-GODOT-PROTOTYPE"
```

- Open **Practice Mode → Vehicle Practice**. Approach the Bastion and press **E**. Press **V** for Close, orbit toward the driver-side window, then press **V** for Cockpit. Accelerate, turn, brake, and reverse while checking the display and hands. Stop and press **E** to dismount. You can launch directly with `-- --vehicle-practice`.
- Open **Practice Mode → Robot Encounters**. Press **T** to cycle Sentinel, Watcher, Mixed Patrol, and Guardian. Watch for the final shot lock, then move out of the line or break it with cover. Press **F2** to reset or adjust difficulty. You can launch directly with `-- --enemy-practice`.

The SUV uses a fixed cabin and the existing skeleton. The door does not open during entry. The progression and combat continue to use the existing enemy roster. See the [license notices](../assets/Prototype-LICENSE.txt) for the CC0 source and derivatives.
