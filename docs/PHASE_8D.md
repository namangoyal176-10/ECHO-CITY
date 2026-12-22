# Phase 8D · District activities

Version 0.9.6. Phase 8C commit `d2f47f9` was the baseline. Meridian Market was developed and tested first. The main streets and return routes stay inside the existing city footprint.

| District | Playable change | Visible change |
| --- | --- | --- |
| Meridian Market | Enter Copperline, talk to the trader, recover stock at the abandoned repeater and defeat the stockyard Sentinel. Two salvage buys the persistent reserve pouch. | A roofed exchange with four usable openings, a front counter, distinct façade and lighting, and a fenced stockyard. The central aisle preserves the approach to the Dispatch Depot. |
| Lantern Court | Bring an apartment filter kit to the caretaker in the existing shelter. One-time salvage and XP, plus integrity recovery. | A community table on the street and a furnished shelter corner. |
| Freight Belt | The Free Roam Freightworks guard is a Titan. Eliminate it by flanking or temporarily disabling the front shield. Existing deliveries still use the depot. | A marked loading rig, taller supports and industrial staging. |
| Floodline Riverfront | Recover a civil-defense cache off the culvert's traffic lane. The loaded relief carrier can be tracked again across the main Floodline bridge. | A rippled river material and lit culvert cache. Original bridge decks carry collision. |
| Glassline Research | Scan the forensic Echo, then route REFERENCE before ISOLATION to recover the transcript. A tougher survey Watcher uses the existing flying rig and attack behavior on the approach. | An optical bus bay, signed lab controls and a forensic hologram. |
| Ashwood Forest | Investigate the ranger log, then disable or defeat the opt-in Stalker before searching its locker. | A marked woodland verge path and a compact abandoned ranger shelter. Existing instanced trees and trunk collision remain in use. |

Copperline increases the complete reserve loads to **44 / 29 / 18**, up from **36 / 24 / 15**. The stockyard, fieldwork and tracker use the Free Roam profile. Progress and payout checks share the existing save keys and one-time collection API. Existing campaign levels, guardian, Echo Memory, clinic, cockpit and Survival systems remain in the regression suite.

## Find and track activities

Use **M** or **MAP** and zoom for overlapping labels. Selecting an activity keeps it distinct from the story objective and displays its current destination. The Lantern objective moves from the caretaker to the kit and back. Discovered Echo Memories appear on the map. **×** clears the tracked item or ordinary map pin.

- **Copperline.** Approach from the west or cut through the north–south aisle. Repeater supplies are in the west communications stall. Read the stockyard log north of the Dispatch Depot, disable the Sentinel and collect its case. Return to Copperline's terminal to make the trade.
- **Lantern.** Walk down the shelter ramp; the caretaker is beside the side wall. The kit is in Apartment 04, near the ground-floor archive.
- **Freightworks and Floodline.** Approach Freightworks from Transit Spine to activate its guard. Use the culvert ramps to find the cache below ground. On the loaded relief delivery, keep moving through the bridge warning and proceed north past the far bank.
- **Glassline.** Find the west-side forensic deck inside the annex. Use **X** or **SCAN**, then route the two switches with **E** or **USE**. The Echo Archive lists the recovered transcript.
- **Ashwood.** Leave Transit Spine on the east verge around world X/Z `(11.5, 817.5)`. Read the log and head to the marked locker.

## Asset sources and streaming

The district changes use the project's existing commercially usable asset library, including the [Quaternius modular kit and marine](../assets/Quaternius-LICENSE.txt), [Sci-Fi Essentials robots](../assets/art6/essentials/Quaternius-Standard-LICENSE.txt), and [Nature Kit](../assets/art6/nature/Quaternius-Nature-Standard-LICENSE.txt). Other model and texture sources are documented in [Phase 6](PHASE_6.md). The Floodline water shader is project code. This pass adds no external asset files.

Market interiors load with their district. Fieldwork props and local lights are built near the player and released outside the activity radius. Existing streamed resource caches, foliage MultiMeshes and Low/Balanced/High settings remain in use. The Titan substitutes for the existing Freightworks patrol. The Ashwood Stalker and the Market Sentinel are single opt-in encounters.

## Mac launch

```sh
godot_bin="$HOME/Documents/Codex/2026-12-14/set-up-my-existing-echocity-folder/tools/Godot-4.7/Godot.app/Contents/MacOS/Godot"
"$godot_bin" --path "$HOME/Desktop/ECHOCITY-GODOT-PROTOTYPE"
```

Both Mac graphical launch attempts exited before rendering a frame. Asset visibility, the river shader's final appearance, lighting, frame rate and Android hardware behavior still need a graphical check. Meridian has the most complete redevelopment in this pass. The other districts have playable additions and targeted dressing. Further district-wide building replacement, art tuning and manual combat balance remain open.

## Results

All 26 local workflow invocations passed under Godot 4.7. The Phase 8D regression covers both side doors at Copperline, a live Sentinel strike, real player Pulse and weapon hits, salvage deduction, reserve capacity after reload, district unload and reload, the Lantern kit and return route, the Freightworks Titan, low-level Floodline culvert traversal, the Glassline scan and puzzle, map clicking and tracking persistence, and Stalker activation with an earned Ashwood cache. The Phase 8C regression also drove through the bridge under pursuit. Older campaign, collision, vehicle, Survival and cockpit regressions ran in the same suite.

The standard 1,800-tick headless scenario changed from 1.66 s to 1.70 s median CPU time and from 411.55 MiB to 414.77 MiB median peak process memory. Each version ran three times on the same Mac. Rendered FPS still needs measurement.

The signed ARM64 upgrade APK has application ID `com.namangoyal.echocity.evaluation.phase3i` and version code 20. Signature v2/v3, signer comparison against 0.9.5, ZIP integrity and 16 KiB alignment passed. Android SDK inspection still reports the pre-existing themed-icon warning. APK SHA-256 is `aa9225cdc4630f1e5b0e6963ffd9998218a93d84f1e4d33bff7699f6fb043877`.
