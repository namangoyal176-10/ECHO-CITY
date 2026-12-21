# ECHO CITY · Phase 4B · 0.6.1

## Root cause

Phase 3G (`001e408`), Phase 3I (`2c25d2a`), and Phase 4 (`7bbd3a8`) all kept the old Meridian Transit Booth backdrop. At the north end of Relay Exchange, its central shutter and SEALED sign were visual faces on a real perimeter wall. Meridian was reachable only by taking the offset road near x = 3.25 m. A parked van, barriers, and shoulder containers narrowed the approach and the booth drew players to the blocked door. Phase 4 made this more apparent by starting The Awakening in Relay and giving the tutorial precedence over interaction prompts. Its early interaction return also blocked optional interactions in other districts. The streamed environments were installed during story play. The restriction combined level layout, signage and interaction routing.

Phase 4 used the same save for Free Roam and Story. Free Roam inherited the story vehicle locks. Its interaction handler could run the legacy story missions even though it held no active campaign level.

## Repairs

- The Relay-to-Meridian crossing now has a matching 6.4 m opening and continuous roadway, directional signs from each side, and an illuminated approach. The transit office is on the shoulder. The parked van and cargo were moved away from the through lane and retain collision. The other closed portals are labeled from their approach sides.
- Story mode leaves public roads and districts open during objectives. The phase rules apply at mission interactables and locations such as the Lantern shelter gate. Optional exploration and district checkpoints remain available. All five playable stories and the ordered rewards are retained.
- Free Roam opens from the main menu, has both vehicle licenses and the three weapons from the start, and opens the Lantern shelter. Combat, relief runs, reserves, and exploration remain playable. Roaming discovery, vehicles, pins and checkpoints write to a separate `roam-` file for each profile. The active story profile retains its own mission state and saved progress.
- The tutorial recognizes movement, camera rotation, jumping, sprinting, opening the map, and calibrating Suit Pulse. Desktop and Android prompts name the corresponding controls. The safehouse has a world marker and distance readout. Confirming Skip Movement Tutorial in Settings completes level 1 and unlocks Dead Channel.
- The full map and minimap use live vehicle positions and additional building, safehouse, route, and restriction markers. Labels are placed to avoid overlaps. Custom pins can be cleared with the button, mouse, or touch.
- Trees, rocks, parked vehicles, streetlights, barriers, bridge rails, and outer retaining walls retain their collision. The existing 960 × 960 m terrain, four vehicle support rays, and 13-chunk budget are retained.

## Verification and measured reach

The new regression walks from the Relay tutorial spawn through Meridian while The Awakening remains unfinished, then reaches Ashwood at **z = 1,029.24 m**. It confirms the tutorial skip, starts Free Roam from the main menu, checks the shelter and map controls, boards and drives the Bastion, then drives the Kestrel across the west and east limits of the central road and both bridges. The run reached **x = −441.80 m to x = 512.11 m**, a tested east-west span of **953.91 m**. The northbound walk reached **956.24 m inside the expanse** from its south seam at z = 73 m. These are reachable spans along the tested corridors. Parcel interiors and terrain across the river retain local barriers.

The extended drive recorded **zero floor faults**, **146 chunk loads**, **137 unloads**, and a peak of **11 active chunks**. A headless Mac run measured **370.8 MiB peak process RSS** including startup and both modes. The previous gameplay suite also exercised the lantern foot link, culvert floor and ramps, depot and shelter routes, enemy navigation, bridge traversal, recovery and save round trips. The new mode test confirms the story save remains byte-identical during Free Roam and resumes Dead Channel after returning.

The signed Android build uses version **0.6.1**, version code **11**, target SDK **36**, and the same package ID and certificate as the Phase 4 APK. Android package, signature and 16 KiB alignment checks passed. Physical device tests require a connected phone. Both graphical attempts from the automation runner aborted before the first frame, leaving graphical quality and rendered performance for manual evaluation.

See the [Mac launch command and Free Roam directions](../README.md).
