# ECHO CITY · Phase 7B · World streaming and boundaries

## Reproduction and root cause

Enemy Practice and Weapons Practice were local Relay ranges. Both skipped the district streaming tick and the expanded-world foundation. Their scene still built the Meridian Through Road sign, its open gate, and a short approach deck. In a fixed-step reproduction of 0.9.0, Raven walked north to **z=22.09 m**, fell to **y=−1.27 m**, then recovered. Story, Free Roam, and Vehicle Practice installed the expanded foundation and loaded Meridian. The split between local practice and open-world modes predates Phase 7. Phase 7 brought the local arena into more prominent use.

## World behavior by mode

| Mode | Where players can go | Save behavior |
| --- | --- | --- |
| Story Campaign | Relay, the adjacent districts and the transit network | Selected story profile |
| Free Roam | Same public roads, bridges and pedestrian links, with the roaming rules | Separate roaming save |
| Enemy Practice | Enclosed Relay combat grounds, with all Phase 7 encounters | Isolated session |
| Weapons Practice | Same enclosure, using the weapons range | Isolated session |
| Vehicle Practice | Full city routes from the Meridian Motor Pool, including both Floodline bridges | Isolated session |

Both combat ranges have visible retaining gates at the Meridian and Lantern openings. The range shows perimeter signs and uses the existing Relay scenery, indoor spaces and practice props. The city map is hidden there. **F2 → Return to Free Roam** is available in all three practice modes and opens the current profile's roaming world. The three direct practice launch flags use the same menu transitions as the main menu.

Meridian and Lantern decks now belong to the permanent world layer, including the existing Lantern stairwell cutout. The district scenes still supply buildings, interiors, signs and encounters. The road and pedestrian approaches retain their original physical alignment. Approach prediction uses Raven's walking velocity as well as vehicle velocity. Expanding chunk streaming discards a staged chunk when it falls outside the new desired set. Only finished, currently relevant chunks become resident.

The expanse has a low-poly decorative terrain skirt, ridge silhouettes, skyline and instanced forests beyond its mapped bounds. This layer has no collision or traversable waypoints. Basin Edge signs mark road endpoints, and Ashwood Trail End signs mark the north edge. Existing physical perimeter and river barriers remain active. Side scenery has a separate layer outside the combat enclosure.

## Verification

- All 20 earlier headless scenarios passed locally. The new five-mode regression also passed. It checks mode initialization, the two training gate collisions, the pause-menu transition to Free Roam, permanent floor collision, the Glassline checkpoint, map pin persistence and the original profile bytes.
- One continuous foot route crossed Relay Exchange, Meridian, Lantern via Market Walk, the Lantern north pedestrian link, Freightworks, the Floodline service culvert and span, Glassline, and Ashwood. Its final northing was **z=1029.23 m**. It sampled the natural Freightworks guard and cleared the optional Glassline guard in the fixture before measuring that entrance.
- The existing continuous motorcycle route measured **953.91 m east to west** across the expanse, reached **z=1028.74 m** north, and recorded zero sampled road-floor faults. A separate existing vehicle run verified both bike and SUV bridge paths.
- The new continuous SUV run from the practice motor pool across the main Floodline bridge reached **z=1028.32 m** and **90 km/h** with zero sampled floor faults. The combined new route sampled 16,083 walking and SUV physics frames.
- The mapped expanse is **960 × 960 m**, starting at z=73. The furthest sampled walking point was **956.23 m north of that entry line**. Relay and the original districts extend south of the expanse.
- The local graphical runner could not draw a frame with either the Mobile or Compatibility renderer. Rendered skyline, sightlines and physical Android gameplay still need a hands-on session. The signed arm64 evaluation APK is 0.9.1, version code 15, with the 0.9.0 application ID and signing certificate. Signature and 16 KiB ZIP alignment checks passed.

## Launch on macOS

```sh
"$HOME/Documents/Codex/2026-12-14/set-up-my-existing-echocity-folder/tools/Godot-4.7/Godot.app/Contents/MacOS/Godot" \
  --path "$HOME/Desktop/ECHOCITY-GODOT-PROTOTYPE"
```

To reproduce the repaired route in practice, launch with `-- --enemy-practice` and walk toward the Meridian opening. The sign now identifies the training perimeter. Use **F2 → Return to Free Roam**, walk north through the signed Meridian Through Road and continue along the Ashwood Transit Spine.
