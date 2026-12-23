# Phase 9E · North Crossing combat repair

## Reproduction and repair

In the 0.9.10 headless reproduction, a left-button press and release between physics ticks left ECHO-X1 at **8 rounds** and the Relay Sentinel at **74/74**. The desktop input handler checked the press to display a locked-weapon message, while the firing simulation only checked whether the button was still held. Mobile already queued taps. Both now use a short shared input buffer. Long presses still fire at the weapon's original cadence. With the repaired game, the same one-click reproduction consumed a round and reduced the Sentinel to **50/74**.

At the same stationary firing position, Raven's low-ready weapon pointed behind the camera-facing player. Its cosmetic muzzle also determined where the simulated bolt began, including when the muzzle was too close to a target. The repair separates the shoulder aim point and swept projectile from the cosmetic muzzle. Cover still stops the projectile. Right-arm IK keeps the weapon on the trigger hand, and left-arm IK supports the rifle and long gun during aim. The pistol uses a single-hand grip. The new low-ready angle, weapon draw blend, and existing reload and recoil clips align the presentation with the shot. A short camera aim assist checks both camera and shoulder line of sight; the existing Android slider can disable it.

Robots had collision shapes for vehicles and damage, and the player's on-foot capsule ignored both. Robots now have a body layer for the player's capsule, check approach spacing, and try alternate paths around solid bodies. Destroyed units disable their hit and contact collision. The Guardian keeps its existing exposed-core rules. Normal and Hard share base enemy integrity. Hard retains its faster reactions, shorter recovery, and higher outgoing damage.

## Play the patrol

1. Open **Missions**, choose **Relay Road Patrol**, and follow **Defeat the Sentinel** north from the safehouse.
2. On Mac, press **1** to select ECHO-X1, hold **right mouse** to aim, and click **left mouse** to fire. On Android, use **SWAP**, **AIM**, and **FIRE**. Use **Q / PULSE** to interrupt the robot.
3. Use **R / LOAD** to recharge the weapon and **F / MELEE** for a close-range strike. **V / DODGE** evades an attack. Shield and Nova cloak retain their unlock and role rules. At high enough campaign clearance, Nova can use shield separately with **B / SHIELD**.
4. Enemy bars appear above nearby visible targets. Confirmed hits show a crosshair marker and robot impact effect. You can enable **Show damage numbers** in the settings. Hits on Raven show their direction. In Free Roam, the safehouse interaction replenishes ammunition and Pulse.
5. A defeated Sentinel plays its shutdown animation, marks the patrol complete, and awards 20 Free Roam XP, one salvage and recovery. Check the mission board after returning to the lobby.

The melee swing sound is original synthesized audio. Existing character, robot, weapon and environment source notices are in [the asset credits](../assets/Prototype-LICENSE.txt) and the [Phase 9D report](PHASE_9D.md).

## Run on Mac or Android

```sh
"$HOME/Documents/Codex/2026-12-14/set-up-my-existing-echocity-folder/tools/Godot-4.7/Godot.app/Contents/MacOS/Godot" --path "$HOME/Desktop/ECHOCITY-GODOT-PROTOTYPE"
```

```sh
adb="$HOME/Desktop/ECHOCITY/build/android-tools/sdk/platform-tools/adb"
"$adb" devices -l
"$adb" install -r "$HOME/Desktop/ECHO-CITY-v0.9.11.apk"
"$adb" shell am start -n com.namangoyal.echocity.evaluation.phase3i/com.godot.game.GodotAppLauncher
```

Keep the previous app installed for an upgrade check. A second run with Nova requires completing Operation Blackout first. Existing saves and mission completion flags remain valid.

## Verification

All 31 local Godot test invocations passed. The new test opens the actual lobby and selects the patrol. Raven uses desktop key and mouse events, and Nova uses touch events. Both walk from the safehouse, cycle the three weapons and equip ECHO-X1, aim, spend ammunition on real projectiles, defeat the Sentinel, reload, and retain completion and the single reward after relaunch. The touch test also uses separate movement, aim and fire contacts. A separate close-range trial verifies physical separation, melee damage without ammunition use, and cooldown. The existing tests exercise all three weapons, the five enemy types, boss vulnerability, cover, the ten story levels, Survival, and vehicles.

The Mac Mobile and Compatibility processes exited before producing a frame. Launch Services also rejected opening the app from the tool session. ADB detected no Android device. These results leave rendered weapon clipping, physical touch ergonomics, device installation, and the graphical combat pass for manual verification.
