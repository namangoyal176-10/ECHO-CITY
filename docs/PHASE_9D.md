# Phase 9D · Operatives and North Crossing

## Play the new operatives

Open **Characters** from Field Operations. Raven starts in Mk II armor on a replacement skeletal mesh. Choose **Heritage Armor and Helmet** to use the original Raven model and its original outfit finishes. Helmet optics and unlocked outfit and visor settings remain saved. The rotatable preview uses the active rig and authored idle. **Armory** previews the factory finish and the optional coatings earned in Levels 4 and 10.

Complete **Operation Blackout** to unlock Nova. Nova uses a distinct sculpted and skinned field uniform, runs 12% faster outside aim and crouch, and can use **CLOAK** on the mobile HUD or **G** on Mac. Cloak lowers robot sight and noise detection for 3.5 seconds at Level 1. Close robots can still detect Nova, and firing, successful Pulse use, or boarding a vehicle breaks the effect. The 14-second recharge prevents continuous use. Echo Pulse remains available.

Choose Nova for Free Roam, both combat ranges, Survival, or Vehicle Practice. Story missions still use Raven to preserve the authored narrative and tutorials. Nova earns 20 character XP from eligible first-time Free Roam rewards. Levels 2 and 3 extend cloak to 4.05 and 4.60 seconds. Level 2 unlocks the Night Survey uniform. Character, outfit, and weapon selections use the existing profile. Free Roam keeps its own earned progress.

## Combat and district changes

- Walk while aiming or reloading now uses upper-body tracks blended with the moving gait. Both operative meshes share the existing weapon sockets, support-hand IK and rider contact system. The cockpit arm subset is cached by mesh so switching the active operative also changes the hands and sleeves shown in the SUV.
- The Sentinel uses the licensed biped chassis. Stalker keeps the low quadruped chassis. Watcher, Stalker, Titan and Guardian use distinct recessed optics, with their existing patrol, windup, shield or core behavior. Watcher lights fade with distance.
- The North Crossing approach at Relay Exchange and Meridian Market adds an aid-point shelter, signs, road markings and collidable cover outside the driving lane. Free Roam players can recover one marked field cell from the aid point. It awards 20 XP and one salvage once per profile. The Relay Road Patrol, safehouse and the existing enterable buildings remain available.

## Asset provenance and mobile budget

| Imported asset | Source | Optimized game mesh |
| --- | --- | --- |
| Raven Mk II | [Grab3D Sci-Fi Soldier](https://grab3d.com/models/characters/sci-fi-soldier/) under [CC0](../assets/operatives/RAVEN-LICENSE.txt) | 38,214 triangles, three PBR maps up to 1,536 px |
| Nova | [Grab3D Female Soldier](https://grab3d.com/models/characters/female-soldier/) under [CC0](../assets/operatives/NOVA-LICENSE.txt) | 32,998 triangles, three PBR maps up to 1,024 px |

The source licenses identify these as AI-assisted base meshes and textures subsequently processed by Grab3D. Phase 9D retains their 24-joint rigs and in-place walk/run clips. gltfpack 1.3 simplified the original meshes while retaining skin weights and named joints. The maps were resized and imported with mipmaps and desktop and Android VRAM compression. Raven's emission mask derives from the source cyan regions. Bridge-area signage and robot optic geometry are project-authored. Previously licensed robot chassis, props, and terrain materials retain their [existing notices](../assets/Prototype-LICENSE.txt).

The work covers North Crossing and its adjacent combat area. Broader city art, face and hair customization, individual finger animation, and a full set of newly captured combat and vehicle animations remain open. Atlas and Cipher are absent from the playable roster.

## Verify on Mac and OPPO

```sh
godot_bin="$HOME/Documents/Codex/2026-12-14/set-up-my-existing-echocity-folder/tools/Godot-4.7/Godot.app/Contents/MacOS/Godot"
"$godot_bin" --path "$HOME/Desktop/ECHOCITY-GODOT-PROTOTYPE"
```

```sh
adb="$HOME/Desktop/ECHOCITY/build/android-tools/sdk/platform-tools/adb"
"$adb" devices -l
"$adb" install -r "$HOME/Desktop/ECHO-CITY-v0.9.10.apk"
"$adb" shell am start -n com.namangoyal.echocity.evaluation.phase3i/com.godot.game.GodotAppLauncher
```

1. Keep the existing app installed for an upgrade test. Open **Continue Game** and check your mission and equipment. Compare Mk II and Heritage in **Characters** and rotate each preview.
2. In a profile past Operation Blackout, select Nova and join Free Roam. Walk north from the safehouse, use the shelter aid crate once, and verify its map marker and one-time reward. Try cloak outside the Sentinel's close range, then fire and verify the effect cancels and recharges.
3. Aim and reload while walking with each weapon. Check grip, hand placement, muzzle clearance, and aim visibility. Mount the Kestrel and Bastion, drive in Chase and Close, and use the Mac Cockpit camera to inspect Nova and Raven's sleeves and steering hands.
4. Compare Low, Balanced and High from the same position. Capture diagnostics for FPS, frame duration, memory and input. Check the Sentinel, Watcher, Stalker, Titan and Guardian in their existing encounters.

## Verification results

All 30 local regression invocations passed. The Phase 9D regression covered the Nova unlock and persistent selection, the mobile cloak input, cloak perception and cancellation on a real shot, the one-time aid crate and saved Nova XP, both vehicle mounts, story Raven, Heritage armor, and all five robot optic profiles. Its largest measured Nova rider contact error was **0.03826 m**. The existing suite also checked Raven's rider contacts, the invisible cockpit-body layer, all ten levels, enemy encounters, map traversal, and Android touch routing.

Three 1,800-tick Mac headless runs had medians of **1.66 s CPU** and **435.91 MiB peak memory**. Phase 9C recorded **1.76 s** and **418.11 MiB**. Both the Mobile and Compatibility graphical processes exited before producing frames. ADB detected no device, so graphical quality in motion, hand clipping, Android FPS, thermals, and installation over 0.9.9 still need manual verification.
