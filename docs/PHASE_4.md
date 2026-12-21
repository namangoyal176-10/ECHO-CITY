# ECHO CITY · Phase 4 · 0.6.0

## Playable campaign

The main menu opens into a scrollable campaign browser with briefings, objectives, difficulty, rewards, completion status, and locks. Continue resumes the active profile from its checkpoint. Start Mission spawns at the selected mission's starting area. The completion screen records the objectives and story discovery, shows the reward and the next level, and supports Continue, Replay and Return to Menu. Armory and Garage changes are applied when entering the world.

| Level | What the player does | First-clear reward |
| --- | --- | --- |
| The Awakening | Walk or run through the access lane, jump, then answer Vale at the safehouse | 100 XP, 1 salvage and a checkpoint |
| Dead Channel | Recover the hidden relay cell, pulse Watcher and restore the street uplink | 180 XP, 1 salvage and a fourth pulse cell |
| Operation Blackout | Retrieve the arsenal, disrupt and defeat Sentinel, take the module and leave through the rear | 300 XP, 2 salvage, three weapons and Kestrel access |
| Last Dispatch | Find the depot fuse, solve the breaker order and climb to the upper archive | 350 XP, 2 salvage and Bastion access |
| Shelter Signal | Find the apartment key, enter the shelter, speak to Imani Vale and install the reserve cell | 420 XP, 3 salvage, 120 minimum suit integrity and a fleet finish |

Discovery caches and the Freightworks-to-Glassline delivery grant one-time exploration salvage and XP. Four salvage buys a suit tier, up to 140 integrity. The Garage manages the Signal Blue finish independently of the cargo delivery award. Progression reaches 1,350 mission XP and nine mission salvage without side rewards. Chapters are cataloged in blocks of ten for 50 slots across five chapters. The Machine Hunt, Escape Protocol, The Underground, Project NEXUS, and The Guardian are marked planned. Only levels 1–5 are playable.

## Saves and open world

The Original progress path remains `user://phase-one.cfg`. The campaign migrates verified milestones into a separate section in that file and retains existing weapons, checkpoints, vehicle records, suit quest state, and exploration. New Game uses a separately named profile. Replay runs the selected objectives with writes disabled. Practice uses the existing isolated ranges. Neither changes the campaign save.

Tree trunks and rocks share the lifetime of their streamed chunk. Streetlight poles, barriers, parked vehicles, containers, and freestanding supports use inexpensive cylinders or oriented boxes. Bridge and culvert approaches remain navigable. The same world collision layer stops Raven and both vehicles. Vehicle impacts use the velocity along the collision normal, with a cooldown and a 26-point cap. Light taps make a softer sound and cause no damage. Metal impacts can emit a small reusable spark burst. Skyline scenery and decorative foliage retain visual-only geometry.

## Verified

- Godot 4.7 imported and ran the project on macOS. All 13 existing checks and two new checks passed. The campaign regression completed five levels, used live pulse and projectile combat, walked the depot ramp and shelter stairs, and confirmed one-time rewards, legacy save migration and byte-for-byte replay isolation.
- Collision checks exercised five obstacle categories with Raven, the Kestrel and the Bastion and drove the motorcycle into a lamp using the normal vehicle controller. The test also confirmed removal of streamed collision after unloading.
- The expanded-world foot route passed in 7,058 ticks with zero floor faults and 11 peak active chunks. The driving route retained 104.4 km/h and 90.0 km/h vehicle limits and recorded zero floor faults.
- The signed arm64 Android APK is version 0.6.0, version code 10, target SDK 36. Signature, 16 KiB alignment and package inspection passed. The APK uses the same package ID and signing certificate as the Phase 3I side-by-side APK, so it is an in-place upgrade for that install. The original evaluation app ID remains separate. The existing themed-icon warning is optional.
- No Android device was connected. macOS graphical launches in this environment aborted before drawing a frame. Actual view, audio, FPS and mobile hardware tests remain unverified. Vale is a stationary in-engine character with text dialogue. The listed future missions and a final NEXUS confrontation remain in the roadmap.

See the [Mac launch command and controls](../README.md).
