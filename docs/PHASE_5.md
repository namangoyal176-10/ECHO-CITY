# ECHO CITY · Phase 5 · 0.7.0

## Chapter One · The Blackout

| Mission | Playable route | First clear |
| --- | --- | --- |
| 6 · The Machine Hunt | Calibrate Echo Vision, crouch and observe a Hunter before it acquires Raven, then climb to the yard’s survey deck and recover the manifest. Disabling the Hunter also yields its last transmission. | 490 XP, 3 salvage, Echo Vision and climbing |
| 7 · Escape Protocol | Collect the north-bank courier drop, board the Kestrel or Bastion and reach both Floodline checkpoints. A pursuing drone warns before attacking a slow vehicle. Dismount and deliver the manifest to Imani Vale. | 550 XP, 3 salvage, fleet repair, recharge and repair parts |
| 8 · The Underground | Descend the culvert, ride the service lift, vault the rail and route emergency power. Read the night shift log, recover the energy sample past the concealed shutter and take the lift out. | 620 XP, 4 salvage, shield, vaulting and sliding |
| 9 · Project NEXUS | Enter the Glassline Annex, read the routing clue, solve the isolated terminal puzzle and recover the classified shutdown order. | 680 XP, 4 salvage, Guardian access and +15% weapon damage |
| 10 · The Guardian | Enter containment, avoid the marked beam, impact circle and rupture rings, expose the core with Suit Pulse, then transmit the command log. The emergency entrance station refills ammunition and pulse cells. | 900 XP, 5 salvage, 160 maximum integrity and Guardian Amber fleet paint |

The mission completion panels include short discoveries; the final panel presents the chapter revelation and opens Free Roam. Ten first clears award 4,590 mission XP and the final City Warden rank. Campaign checkpoints for the added missions live in the existing profile. Guardian defeat resumes at its command log. Retreating or recovering mid-fight restarts the encounter from full boss health. Replay resets only the selected scenario and does not write rewards or progress.

## Mechanics and production

- The Hunter uses the existing navigation, vision, sound investigation and attack logic with its own scan cone, cadence, pursuit and search tuning. Its model is a finish and scale variation of the licensed animated Sentinel rig. The Guardian uses a heavier variation of the same rig with a separate core, attack warning geometry and phase controller. The pursuit drone reuses the Watcher asset.
- Story climbing and vaulting follow short, collision-aware paths. Unlocked Raven can also attempt low mantles or vaults while moving and jumping if the landing capsule fits. Sliding uses a lower capsule and requires sprint momentum. A timed dodge evades strikes. Echo Vision identifies nearby active enemies and objective signals. The shield absorbs damage for a limited time on a cooldown.
- The underground chambers use mission lifts, three-dimensional interior routes, animated doors, textured kit props, custom lighting, and audio cues. Terminal hacking is an in-game symbol routing puzzle. Incorrect orders reset the sequence while leaving the terminal accessible.
- The 960 × 960 m expanded city, streamed chunk cap, existing gameplay and separate Free Roam progress remain. Chapter installations are created for their story mission. Levels 11–50 remain on the roadmap.

## Verification

The automated chapter route completes levels 6–10 sequentially with a single saved profile. It verifies detection, a real rooftop climb, the vehicle chase and crossing, the crawl-height slide and vault, correct and incorrect circuits, all three Guardian warning patterns, actual Suit Pulse and projectile damage, rank and rewards, and a replay with byte-identical save data. Escape Protocol also passed separately with the Bastion SUV. The legacy suite still covers levels 1–5, both vehicles, enemy navigation, save round trips, and Free Roam traversal.

On the Mac test runner, the Chapter One extension and replay ran **5,734 simulated physics frames**, used **4.678 s CPU time**, and reached **403.5 MiB peak process memory**. The extended Free Roam drive used **7.610 s CPU** and **420.0 MiB peak memory**, with **11 peak resident chunks and zero sampled road-floor faults**. These measurements are from fixed-step headless runs.

The Android evaluation uses version 0.7.0, version code 12, target SDK 36 and arm64. The package ID and signing certificate match Phase 4B. Signature verification and 16 KiB alignment passed. The graphical runner could not draw a frame in either the Mobile or Compatibility launch. Character and lighting appearance, audio mix, rendered FPS and physical Android behavior await hands-on testing. Dialogue is text with sound cues.

See the [launch command and controls](../README.md).
