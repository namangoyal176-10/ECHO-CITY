# ECHO CITY visual direction

Meridian is a transit city left running after its people vanished. The showcase follows a single street from Meridian Gate through shuttered storefronts and abandoned freight. Helix Corporate carries the same evacuation story indoors through running emergency lights, abandoned equipment, and a reserve energy cell.

| Element | Direction |
| --- | --- |
| Night and distant architecture | Ink blue `#151E31`, fog blue `#313F50`, neutral graphite `#364652` |
| Ordinary light | Warm amber `#F2A95E` for old transit fixtures, emergency stripes and street signs |
| Useful light | Cyan `#4FE3F4` for powered terminals, suit optics and access points. Use violet as a district accent and reserve sharp red for danger. |
| Raven | One articulated graphite suit. Read the visor, backpack, shoulder profile, gloves and boots in silhouette before adding panel detail. Keep lit material confined to optical elements. Use fabric or polymer at moving joints. |
| Patrol units | Broad walking Sentinel, airborne Watcher, heavy Hunter and longer Stalker silhouette. Keep their original alert and damage signals recognizable regardless of graphics preset. |
| Exterior | Layer broad plaster, metal storefronts, worn curb decking and wet asphalt. Use modular freight, plantings, chipped road clutter and the Meridian transit ad as points of interest. Preserve clear collision routes around the existing barricades. |
| Interior | Worn floor lanes and physical ceiling strips establish the Helix corridor. Surface-lit terminals, rack hardware and placed belongings should show how the rooms were used. Emergency fixtures should still read with the main light circuit off. |

Bake readable base color before adding normal maps. Landscape materials use repeatable 512px tiles. File formats for runtime delivery are embedded GLB and JPEG or PNG. Include units, orientation, named animation clips and a stable grip joint when adding a rig. Keep meshes small enough to pass the asset importer’s vertex and joint budgets, preserve the asset’s license record and share textures. Check silhouettes at the normal camera distance and on Low settings. Use medium-distance fog and local contrast to frame the scene before adding more emissive effects.

Review the two test starts on macOS and on a physical Android device. Check leg and hand contact, collision near the freight truck and planters, HUD readability at small landscape resolutions, and the powered and unpowered lobby. The first pass of the showcase should be judged on the rendered game and real device frame pacing. See the implementation and launch instructions in the [Step 7F report](ECHO_CITY_STEP_7F.md).
