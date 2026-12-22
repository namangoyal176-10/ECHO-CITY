# Phase 8B · Cockpit, Echo Memory and Survival

Version 0.9.4 on `codex/godot-phase-1`. The Godot prototype stays in its existing folder. The original native project is separate.

## Cockpit diagnosis

The Bastion GLB audit counted 14,652 opaque body triangles and 2,361 blended glass triangles. Quantized vertex comparison found zero exact duplicate triangles within either mesh or between these two meshes. The old runtime override drew the windshield double-sided, with blended transparency and depth writes disabled. Multiple glass surfaces could therefore contribute to the same pixel. The cockpit now omits the exterior glass pass and the exterior suit while retaining the opaque frame, dashboard, steering wheel and skinned forearms and hands. The exterior cameras keep the driver and a lower-reflection front-face glass pass. The existing driver eye coordinates are exposed through a named marker. The near clip and hand geometry mask constrain clipping at that point.

The collision and camera checks ran headless. Both macOS graphical attempts, using Mobile and Compatibility, exited with status 134 before drawing a frame. There are no Phase 8B gameplay screenshots. The apparent cabin reflections, steering pose and framing still need visual review.

## Combat and activities

- Heavy hits during the early part of a Sentinel or Watcher windup interrupt the attack. The final lock still leaves players a predictable dodge window. Guardian retains phased attacks, interruption, an exposed core and its dedicated soundtrack. Core collapse now has a short visual flare and impact cue.
- Stalker uses a low quadruped silhouette, a short warning before its contact attack and a mechanical servo cue. Titan is slower and has a visible front shield. A hit from behind damages Titan. Pulse or THUNDER drops the shield. Both use the existing navigation and difficulty systems.
- Five Survival waves use at most three live opponents. A break allows one health, ammo and Pulse resupply. The best score and clear reward are per save profile and per difficulty. Clearing all five waves makes later breaks heal 38 integrity instead of 26. Records use a separate file and the arena does not write the campaign profile.
- Echo Memory has three holograms tied to supplies, a security station and a survivor. Activating one pins the follow-up location. Rewards are granted once in the current save, with the campaign and Free Roam using their established separate profiles. The archive shows recordings from both profiles.
- Transit Trial runs on existing roads with both vehicles. The three-gate course awards XP and salvage on the first clear and updates the saved fastest time on replays. The automated driven route used the motorcycle.

The Stalker reuses the Quaternius QuadShell rig and Titan reuses the Trilobite rig with a different silhouette, finish and shield. The Echo Memory silhouettes use the existing rigged marine. The robot kit is CC0 under the [Quaternius Sci-Fi Essentials Kit notice](../assets/art6/essentials/Quaternius-Standard-LICENSE.txt). The marine uses the existing [Quaternius notice](../assets/Quaternius-LICENSE.txt). The three new sound cues are synthesized by [tools/author_audio.py](../tools/author_audio.py) and play through the existing Effects bus.

## Manual Mac verification

```sh
godot_bin="$HOME/Documents/Codex/2026-12-14/set-up-my-existing-echocity-folder/tools/Godot-4.7/Godot.app/Contents/MacOS/Godot"
project="$HOME/Desktop/ECHOCITY-GODOT-PROTOTYPE"
"$godot_bin" --path "$project"
```

- Add `-- --vehicle-practice` after the project path. Board the Bastion, switch Chase → Close → Cockpit with **V**, and turn both ways while looking through the windshield. In Cockpit, check that the wheel, hands and dashboard remain readable. In exterior views, check that Raven is visible.
- Add `-- --survival` to start the arena. Play all five waves. Use **E** between waves, beat the Titan by flanking or disrupting it, then restart under **F2** and check the best score and improved resupply.
- For Echo Memory, choose **Free Roam** and approach the east side of Relay Exchange, the Bastion Freightworks checkpoint and the Glassline Research checkpoint. Scan each marker with **X** on foot, read the recorded clue and use the marked follow-up. Reopen **Story Campaign → Echo Archive** to verify collection.
- In Free Roam, drive north from the Meridian Motor Pool along Transit Spine. Press **E** at the Transit Trial beacon around world coordinates `(5.6, 109)` in X/Z, then drive through the three marked gates. Return and beat your time.
- In Story Campaign, select Level 3 for Sentinel and Level 10 for Guardian. Check the early windup interruption, the Guardian phase changes and the defeat sequence. The Free Roam patrols remain on their existing routes.

## Remaining verification and scope

The cockpit visuals, balance across all difficulties and Android hardware FPS require manual play. This update layers three optional discoveries and one driving activity onto the existing ten missions. A wider district encounter redesign, new enemy sculpts, and a full material and animation pass remain open.

## Verification results

The first Linux CI run reported a Godot resource initialization error during the forced threaded headless traversal, although the traversal itself completed. CI now uses the same main-thread resource loader as other headless runs, with the same traversal and streaming assertions. Graphical builds retain background loading.

All 24 workflow test invocations passed on macOS with Godot 4.7. The suite includes the original smoke routes, all ten missions, vehicle and cockpit checks, streaming and collision checks, plus the new survival, Echo Memory and driven Transit Trial regression.

The 1,800-tick headless showcase benchmark took a median of 1.66 s CPU and 405.20 MiB peak process memory at 0.9.3, and 1.74 s CPU and 407.03 MiB at 0.9.4. Each median uses three runs on the same Mac. This measures the original showcase simulation. It provides no rendered FPS measurement.

The signed 0.9.4 ARM64 upgrade APK preserves the 0.9.3 application ID `com.namangoyal.echocity.evaluation.phase3i` and signer certificate. Signature v2/v3, ZIP integrity and 16 KiB shared library alignment passed. Android SDK inspection reports the existing themed-icon resource warning.
