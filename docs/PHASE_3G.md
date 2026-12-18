# ECHO CITY · Phase 3G · 0.5.0

## Playable footprint

The streamed extension is **960 × 960 meters**, or **0.922 km²** of surveyed footprint. The river occupies 64 m of its north–south width. Approximately **0.86 km²** is land before subtracting building footprints, plus the bridge decks and the original three districts. Relay Exchange, Meridian Market and Lantern Court retain their missions, combat and practice ranges. The new areas include three authored, walkable sites:

| Location | What is playable |
| --- | --- |
| Bastion Freightworks | A freight yard, future parking marker, two building exits, a security patrol, local dispatch and a locked reserve room |
| Floodline Pump Station | A riverside checkpoint, pump hall with two exits, a separate walk-through underground culvert and two open bridge crossings |
| Glassline Research Annex | A two-exit research building, an exterior recovery station, a security patrol, a local dispatch and a secure equipment room |

South Grid, the Freight Belt, Glassline Corridor and Ashwood are connective or seeded exploration areas. They contain styled parcels, park groves and occasional field reserves. The full hospital, metro, military facilities, headquarters and a fully authored downtown remain outside this release. The highway and parking anchors support future transport development. Driving remains future work.

The north road continues directly out of Meridian Market. The north passage out of Lantern Court takes a second path to the wider city. Follow the transit spine, or cross the river on either the western or eastern bridge. The Floodline service culvert descends about 2.57 m below the promenade and returns to the surface at its other end. Interactive dispatch terminals open local reserve rooms. Recovering supplies restores actual player resources and records collection in the save. The map opens with **M**. Drag to pan, scroll or use **+ / −** to zoom, and click or tap to set a pin. Right-click clears a desktop pin.

## World implementation and audit

The prior streamer placed temporary shutters across completed connections while scenes loaded. The shutters are gone. Legacy approach decks stay in the scene, and the streamer commits the adjacent district before the player leaves the deck when the background request is unusually slow. Market's north perimeter and Lantern's north perimeter previously blocked further travel. Both now have aligned, signed openings. The two Exchange mission shutters retain their working behavior.

Large-world terrain collision, the connecting deck, highway surface, bridge decks, their guardrails, and the culvert are resident. This prevents chunk release from removing the support beneath Raven. Rivers and perimeter retaining walls define the outer limits. Invalid positions return to the most recently activated recovery station. A wide checkpoint remains compatible with the existing campaign save and yields to a subsequently activated legacy checkpoint.

The expansion uses configurable grid cells with **64 m** as the saved campaign default. It requests a reusable palette through Godot's threaded ResourceLoader, prioritizes nearby cells, builds one geometry batch per physics tick and releases stale nodes with hysteresis. The active chunk cap is **13**. Shared geometry cache entries are capped as well. Authored hubs stream at separate distances, and decorative interiors have their own near-load and far-release thresholds. Pulse interactions, projectile collision and the Phase 3F brain also apply to nearby expanse patrols. Ground guards use local navigation regions, and enemies spawn outside a minimum player distance. Defeated patrols, field reserves, hub milestones, checkpoints, map pins and discovered cells persist independently of scene nodes.

Generation uses a fixed seed mixed with integer cell coordinates. The geographic bands influence architecture, height and vegetation. Roads and authored entrances reserve space ahead of parcel placement. The main story sites are authored. The finite world bounds are independent of the grid size. The same scheduler can address a larger configured footprint, with content and graphics profiling still required at 4 km scale.

Seeded trees, road markings and distant silhouettes use MultiMesh batches. Expanse streets reuse the existing PBR asphalt, pale pavement, imported building façades and vehicle models. The original Kenney pine is CC0. Its source license and the verified archive reference are in the [asset notices](../assets/Prototype-LICENSE.txt). Open-weather fog is lighter in the expanse. Low, Balanced and High settings are retained.

## Test and performance evidence

- The Lantern link smoke test crossed the old perimeter with no floor fault.
- The expanse smoke test crossed Meridian's seam, used all three facilities' front and rear openings, walked the culvert and bridge, checked the locked reserve and map projection, and round-tripped progress, a defeated patrol, waypoint and checkpoint state.
- The threaded stress route covered **25,308 simulated ticks**, revisited both bridge routes and Ashwood, and discovered **33 unique cells**. It recorded **141 chunk loads, 132 releases, 11 resident chunks at peak and zero floor faults**. Four later samples contained nine resident chunks each and approximately **214–216 MiB** of Godot-tracked memory. Peak process RSS was **374.8 MiB**. This is one extended run, with no evidence of unbounded growth on the route tested.
- The same stress run measured a **0.94 ms** maximum staged geometry batch, **2.43 ms** maximum expanse update, and **15.72 ms** maximum wall time from a cell request to completed attachment. Those are headless measurements. GPU timing, render spikes and playable FPS were unavailable.
- On four alternating 1,800-tick runs of the shared Dead Channel workload on this arm64 Mac, Phase 3F and 3G median process CPU times were **1.404 s and 1.395 s** and median peak RSS was **357.1 MiB and 373.1 MiB**, respectively. The small timing difference is within run-to-run variation.
- Existing weapon, practice, district, mission and AI regressions were retained. The test workflow also exercises both new expanse routes.

Both graphical capture attempts ended before a rendered frame in the automation session. Visual cohesion, actual frame rate and physical Android gameplay remain unverified. The 30 FPS Android target remains a target. See the [launch and test commands](../README.md).

The signed **0.5.0** arm64 Android evaluation APK uses version code 7, target SDK 36, the existing package ID `com.namangoyal.echocity.evaluation`, and the existing evaluation certificate. Signature verification and 16 KiB ZIP alignment passed. Android's inspection tool continued to warn about the optional themed icon resource.
