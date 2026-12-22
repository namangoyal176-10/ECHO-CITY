# Phase 8C · Relay Exchange

Version 0.9.5. This pass concentrates on Relay Exchange and adds a moving threat to an existing Free Roam relief route. The city footprint and ten-mission campaign remain in place.

## Baseline audit

Phase 8B commit `e4329bb` passed GitHub Actions. Its automated gameplay scenario passed again before changes. It covers all five Survival waves, a live Stalker contact strike, Titan shield and Suit Pulse interactions, the three Echo Memory recordings, the driven Transit Trial, reward persistence and campaign-save isolation. The cockpit has a dedicated eye point and rendering layers covered by headless regression checks. Its framing, reflections and hand placement still need a graphical review.

## Playable changes

- **Relay Night Clinic.** The earlier alley now has a covered entrance, triage room, locked ward, side service exit and a roof reached by a continuous ramp. Route the three breaker controls in order. The Free Roam encounter uses one existing Stalker that spawns after you read the dispatch and enter. The survivor leaves via the staff corridor once the threat is clear or temporarily disabled.
- **Rewards.** The evacuation grants ten extra points of maximum integrity for the active profile, plus XP and salvage. A separate roof cache holds a survey record, a Pulse cell within the current capacity, XP and salvage. The record appears in the Echo Archive. The campaign and Free Roam keep separate saves, and replays and practice leave both intact.
- **Maintenance Store.** The original roof relay still unlocks the existing maintenance reward. The store moved to the rear service yard because its old shutter and two walls occupied the new clinic's footprint. The map and traversal test follow the new location. Existing saved unlocks are read from the same keys.
- **Relief pursuit.** On the Free Roam Freightworks delivery, a Watcher picks up the loaded carrier on Transit Spine and warns before striking. Movement above the warning threshold or solid cover can prevent damage. Reach Floodline and the relief vehicle loses its tail. The destination, original delivery reward and both supported vehicles remain available.
- **Opening.** The Awakening uses a short in-engine shot toward the shelter with Vale's dispatch. A movement input, key press or tap can cut to the normal camera. The original tutorial skip still unlocks Dead Channel. The first dispatch log now connects the blackout to the canceled relief calls before the Watcher and uplink objective.
- **Environment.** The clinic and surrounding street use fitted kit facades, shutters, planters with imported vegetation, a ramp with rails, practical lights and curb markings. Clear, rainy and foggy presets keep different visibility ranges. Local fog is reduced, including indoors. Low, Balanced and High remain selectable.

The visual pass reuses the existing licensed asset library. The notices for the [Quaternius kit and humanoid](../assets/Quaternius-LICENSE.txt), [CC0 Watcher model](../assets/art6/essentials/Quaternius-Standard-LICENSE.txt) [Quaternius Nature Kit](../assets/art6/nature/Quaternius-Nature-Standard-LICENSE.txt) and [Phase 6 artwork](PHASE_6.md) identify the original assets and sources. This pass adds no asset downloads.

## Manual verification

```sh
godot_bin="$HOME/Documents/Codex/2026-12-14/set-up-my-existing-echocity-folder/tools/Godot-4.7/Godot.app/Contents/MacOS/Godot"
"$godot_bin" --path "$HOME/Desktop/ECHOCITY-GODOT-PROTOTYPE"
```

1. Start **The Awakening** with a new profile. Watch or skip the street shot, complete or skip the tutorial, then follow Dead Channel through the first Watcher encounter and uplink reward.
2. In **Free Roam**, approach the clinic's mint canopy from the east pavement of Relay Exchange. Use **E** at the dispatch, enter and handle the Stalker. Try an out-of-order control first, then route **AIR → RELAY → DOORS**. Check on the patient, verify the integrity increase and leave through the staff door. Follow the marked outside ramp up and back down from the roof.
3. Drive to Bastion Freightworks and use the depot post to load relief supplies onto a motorcycle or SUV. Follow Transit Spine toward Floodline. Slow down during a warning to check the chassis impact, then accelerate to clear the route and continue to Glassline.
4. To review the existing cockpit, add `-- --vehicle-practice`, enter the SUV and cycle cameras with **V**. To verify Survival visually, add `-- --survival`.

## Verification limits

Mac Mobile and Compatibility graphical attempts exited with status 134 before drawing a frame. The opening camera, indoor lighting, survivor animation, cockpit framing and rendered FPS remain pending hands-on review. No gameplay screenshot was produced. The broader district-by-district art pass, more enterable facilities, and additional open-world elite encounters remain open.

## Test and build results

All 25 local workflow test invocations passed with Godot 4.7. The new scenario walked continuously through the front door, opened the ward shutter, tested the real Stalker strike and both player counters, left via the staff exit, climbed the roof ramp and returned to the street. It also checked one-time XP and salvage, the suit capacity change, save persistence, profile isolation, and both damage and escape during the driven relief pursuit. The original maintenance-store smoke test still verifies its roof unlock, physical shutter clearance and saved reward.

| 1,800-tick headless showcase, median of three runs | 0.9.4 | 0.9.5 |
| --- | ---: | ---: |
| CPU time | 1.69 s | 1.56 s |
| Peak process memory | 406.48 MiB | 411.64 MiB |

The benchmark covers the standard headless showcase path. Rendered frame rates and the opening shot must be measured in a graphical session.

The Android export produced a signed ARM64 upgrade APK for `com.namangoyal.echocity.evaluation.phase3i`, version code 19. The certificate matches 0.9.4. Signature v2/v3, 16 KiB alignment and ZIP integrity passed. The existing themed-icon warning remains visible in SDK inspection. Physical Android gameplay remains unverified. SHA-256 is `5804652b8adc1e77aa659a76d0015bf8be5e5e1e13af9343afcd98373b8157f8`.
