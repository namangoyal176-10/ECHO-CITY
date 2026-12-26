# ECHO CITY — The Silent Apocalypse

ECHO CITY is a native Godot 4.7 action-exploration game. In 2087, municipal AI NEXUS takes control of the city. Raven restores communications, traces the takeover to a classified archive and helps Imani Vale send a survivor beacon. Chapter One contains ten playable missions and closes with the Guardian encounter.

## Launch on macOS

```sh
godot_bin="$HOME/Documents/Codex/2026-12-14/set-up-my-existing-echocity-folder/tools/Godot-4.7/Godot.app/Contents/MacOS/Godot"
"$godot_bin" --path "$HOME/Desktop/ECHOCITY-GODOT-PROTOTYPE"
```

You can also open `project.godot` with Godot 4.7 and press **F5**. Both open the main menu.

## Phase 10B · Active Market Patrol

The Market Sentinel and Watcher now engage from the Quick Battle opening, pursue, react to cover and coordinate their firing. The Depot Stalker sidesteps and the Titan telegraphs attacks. Use **F2 / SET → Restart Quick Battle** to reset the current run. See the [Phase 10B report](docs/PHASE_10B.md) for the root cause, gameplay checks and the signed Android evaluation update.

## Phase 10 · Meridian Market Quick Battle

Choose **Quick Battle** in the lobby to start armed and near enemies in the redesigned Meridian Market. Clear the patrol, enter Dispatch Depot and escort the technician through the north shutter. A first clear unlocks an Elite run with a Titan. Both variants award first-clear XP and salvage in a separate Free Roam ledger from the campaign.

The Android 0.10.0 evaluation uses a separate app ID and can be installed alongside the existing game. See the [Phase 10 report](docs/PHASE_10.md) for the play route, asset licenses, verification and signing details.

## Phase 9E · Combat repair

North Crossing now gives a clear Sentinel objective and control prompts. Quick desktop clicks and Android taps use the same shot queue. Weapons aim from the shoulder and retain their visible muzzle and grip. Use **F / MELEE** in close combat. Robots physically block on-foot movement and keep their attack spacing. Health bars, damage direction, and optional damage numbers show what each hit did.

See the [Phase 9E report](docs/PHASE_9E.md) for the root cause, combat controls and Android upgrade instructions.

## Phase 9D · Operative wardrobe and North Crossing

Raven's Mk II rig replaces the default mesh, and the original armor remains selectable. Complete Operation Blackout to unlock Nova for Free Roam, Survival, and Practice. Nova trades the shield input for a short optical cloak and earns character XP from first-time Free Roam rewards. The Armory adds earned weapon coatings. North Crossing adds physical cover, a visible aid point and a one-time field cell reward.

See the [Phase 9D report](docs/PHASE_9D.md) for asset credits, scope and the Mac and OPPO test route.

## Phase 9C · Field operations

Cold starts open a lobby with an inspectable 3D Raven, mode selection, and mission dispatch. In Free Roam, the Relay Road Patrol offers an early Sentinel encounter on the north road past the safehouse. The mission board links directly to story, rescue, exploration, combat, hacking, and driving objectives. The map shows surveyed structures, nearby robots, supplies, and tracked destinations. Settings include optional automatic sprint and a rotating minimap. Earned salvage can upgrade Echo Pulse and calibrate each weapon.

See the [Phase 9C report](docs/PHASE_9C.md) for launch, the Android test route, asset credits, measurements, and remaining work.

## Phase 9B · Android gameplay repair

Android cold launches open the main menu after a short loading screen. Choose **Continue Game** for your existing campaign, or open **Free Roam**, **Survival Mode** or **Practice Mode** directly. Free Roam and Vehicle Practice let you board either vehicle right away.

Balanced uses 90% 3D render scale at a 30 FPS cap by default. Use **SET** to adjust the image, move the touch clusters, or enable and export diagnostics. **MAP** sits above the minimap. **CAM** cycles the two exterior vehicle views.

See the [Phase 9B report](docs/PHASE_9B.md) for installation and the consolidated OPPO retest.

## Phase 9 · Android

The Android build starts on **Low at 30 FPS**. Open **Settings** to adjust resolution, shadows, view distance, vegetation, effects, the frame cap, touch size and position, opacity, camera sensitivity and aim assistance. Move with the left thumb and drag the right side to look. Driving shows separate steering, acceleration, brake/reverse and handbrake controls. **CAM** cycles exterior views on Android.

See the [Phase 9 report](docs/PHASE_9.md) for signed upgrade instructions, the release bundle build and the consolidated Android test route.

## Phase 8D · District activities

Start in **Free Roam**. In Meridian Market, find the **Copperline Equipment Exchange** just south of the Dispatch Depot. The vendor points to the abandoned repeater and the guarded stockyard. Their one-time salvage rewards pay for a persistent ammo reserve pouch.

Open the city map with **M** or **MAP** and select an activity marker to track it. Lantern residents need a filter kit, the Floodline culvert hides supplies, and the Glassline forensic Echo contains a circuit clue. Freightworks has a Titan, and the Ashwood ranger locker draws a Stalker. The relief carrier faces a second pursuit on the Floodline bridge.

The [Phase 8D report](docs/PHASE_8D.md) includes routes, controls, test coverage and asset notices.

## Phase 8C · Relay Night Clinic

In **Free Roam**, look for the mint **Night Clinic** sign on the east side of Relay Exchange. Read the emergency dispatch, route **AIR → RELAY → DOORS**, and defeat or disrupt the Stalker before evacuating the ward survivor. The staff door opens onto the exterior service passage. Follow the outside service ramp to the roof survey cache and read its record in **Story Campaign → Echo Archive**.

Load relief supplies at Bastion Freightworks and drive the carrier north along Transit Spine to Glassline. A Watcher tracks loaded vehicles between Freightworks and Floodline. Keep moving when the warning appears, or put solid cover between the Watcher and your vehicle.

**The Awakening** starts with a brief in-engine view of the street. Move or press a control to skip the shot, or open **F2 → Skip Movement Tutorial** to proceed directly to Dead Channel. See the [Phase 8C report](docs/PHASE_8C.md) for the clinic route, rewards, assets and verification.

## Phase 8B · Echo Memory and Survival

- **Cockpit.** In Vehicle Practice, board the Bastion with **E** and cycle Chase, Close and Cockpit with **V** or **CAM**. Cockpit uses the DriverEye marker and a separate view of Raven’s hands, dashboard and windshield frame.
- **Echo Memory.** Use **X** or **SCAN** at traces outside Relay Exchange, Bastion Freightworks and Glassline Research Annex. Each recording points to a follow-up objective. Read recovered logs under **Story Campaign → Echo Archive**. **Q** remains Suit Pulse.
- **Survival.** Open **Practice Mode → Survival · Five Waves**. Read the attack cues, close the gap on ranged enemies, dodge the Stalker’s lunge, and flank the Titan or drop its shield with Pulse or THUNDER. Press **E** or **USE** between waves for one resupply. Clear all five waves to earn a reusable trauma kit for later runs at that difficulty.
- **Transit Trial.** In Free Roam, use the beacon on the east side of Transit Spine, north of the Meridian Motor Pool, while driving either vehicle. Pass the three gates before time runs out to set a record and earn a first-clear reward.

The [Phase 8B report](docs/PHASE_8B.md) has locations, manual verification, asset sources and test evidence.

## Phase 8 · Cockpit and presentation polish

Use **Practice Mode → Vehicle Practice**, enter the Bastion with **E**, and press **V** twice for Cockpit. The revised eye point and windshield leave more road in view. The cockpit uses the same skinned hands on the steering wheel while exterior cameras show the full suit. **CAM** switches exterior views on Android.

The city has clearer default weather, a soil surface in Ashwood and updated streets and entrances. The HUD has a dedicated vehicle readout. All ten missions open with a short dispatch from Vale. See the [Phase 8 report](docs/PHASE_8.md) for test evidence, remaining art work and the manual review route.

## Phase 7C · Bastion cabin and combat repairs

Open **Practice Mode → Vehicle Practice**, board the Bastion with **E**, and press **V** to cycle Chase, Close and Cockpit. Android uses **CAM**. In **Robot Encounters**, **T** still cycles Sentinel, Watcher, Mixed Patrol and Guardian. The patrols now engage across the main approaches and mark their shot lock before firing. See the [Phase 7C report](docs/PHASE_7C.md) for the root causes, test evidence and controls.

## Phase 7B · Practice boundaries and world streaming

Enemy and Weapons Practice use an enclosed Relay range. **F2 → Return to Free Roam** opens the full city from any practice mode. Story, Free Roam and Vehicle Practice use the same public roads and bridges. See the [Phase 7B report](docs/PHASE_7B.md) for the root cause, traversal results and signed upgrade details.

## Phase 7 · Live robot combat

Open **Practice Mode → Robot Encounters**. **T** cycles Sentinel, Watcher, Mixed Patrol and Guardian. **F2** opens the encounter selector, difficulty and reset controls. The arena includes live enemy damage, all three weapons, Suit Pulse, Shield, Dodge and Echo Vision, with an isolated session. Normal campaign difficulty is saved through **Settings → Combat difficulty**. See the [Phase 7 report](docs/PHASE_7.md) for the reproduced defects, launch command and verification.

## Phase 6 · Visual and presentation pass

The Relay Exchange street, streamed roads and Ashwood groves use new materials and scenery. Sentinel, Watcher and the Guardian use distinct rigged robots. ECHO-X1, INFERNO and THUNDER use textured models on the existing weapon sockets. On **Low**, the city uses the simpler sky and tree meshes. **Balanced** and **High** add HDR lighting, nearby foliage and stronger shadow settings.

From **Armory → Suit Customization**, preview Raven and equip armor finishes, visor colors and helmet optics. Complete levels 4, 5, 6, 8, 9 and 10 to unlock more choices. Changes save to the selected campaign profile and carry into Free Roam. The Armory and Vehicle Garage also have 3D previews. The [Phase 6 report](docs/PHASE_6.md) lists asset sources, verification, and a manual visual review route.

## Phase 5 · Chapter One complete

Pick **Story Campaign** or **Level Selection**. Finishing Shelter Signal unlocks **The Machine Hunt**, followed by **Escape Protocol**, **The Underground**, **Project NEXUS**, and **The Guardian**. An existing Phase 4B save with five clears can start Level 6 immediately.

| Control | Ability |
| --- | --- |
| **X** or **SCAN** | Echo Vision reveals nearby signals for five seconds |
| **E** or **USE** at marked grips | Climb to observation decks or vault maintenance rails |
| **Space** while moving toward low cover | Mantle or vault when the landing is clear |
| **C** while sprinting, or **CROUCH** while running at full touch input | Slide under low clearance |
| **V** or **DODGE** | Evade a strike |
| **G** or **SHIELD** | Raise the timed energy shield after recovering the vault sample |
| **Q** or **PULSE** | Expose the Guardian's core, then fire into the cyan ring |

Use the lit approach to Glassline and the marked lifts for the underground missions. Replays start the selected mission in an isolated session. See the [Phase 5 report](docs/PHASE_5.md) for level objectives, the upgrade path, verification and limits.

## Phase 4B · Seamless open world

From the main menu, select **Free Roam**. From gameplay, use **F2 → Return to Main Menu → Free Roam**. On Android, use **SET** to open the same menu. Follow the illuminated north crossing through Meridian Market. The Kestrel and Bastion are at the Meridian Motor Pool beyond the market’s north gate. Press **E** on Mac or **USE** on Android to board.

The same road is open during **The Awakening**. Follow the tutorial prompts for movement, look, jump, sprint, map, and Suit Pulse. Press **E** at the marked safehouse beacon to finish. Experienced players can choose **F2 → Skip Movement Tutorial → Skip Tutorial** and start Dead Channel.

Use **M** or **MAP** for the city map. Drag to pan, scroll or press **+ / −** to zoom, click or tap to pin, and press **×** to clear the pin. The map distinguishes public buildings, safehouses, vehicles, story locks, and unfinished sites. See the [Phase 4B report](docs/PHASE_4B.md).

## Phase 4 · Story campaign

| Level | Mission | Gameplay |
| --- | --- | --- |
| 1 | The Awakening | Test movement and jumping, then answer Vale at the safehouse beacon |
| 2 | Dead Channel | Search the Exchange, disable the Watcher and power the uplink |
| 3 | Operation Blackout | Equip the arsenal, defeat Sentinel and extract the NEXUS module |
| 4 | Last Dispatch | Recover a fuse, route the depot breakers and climb to the archive |
| 5 | Shelter Signal | Open the shelter, find Vale and power the rescue transmitter |

**Level Selection** shows briefings, rewards and unlocks. **Free Roam** opens all public districts, provides both vehicles and the three weapons, and keeps its own exploration and vehicle save for the selected profile. **Practice Mode** offers weapons, robots and both vehicles. The Armory equips unlocked weapons and spends salvage on suit integrity. The Garage shows vehicle unlocks and equips the campaign fleet finish.

**New Game** creates a separate profile. Switch saves in **Settings → Campaign profile**. The Original progress profile reads the prior save and retains equipment, exploration, vehicles and checkpoints. Replays and practice leave campaign progress untouched. Use **F2 → Return to Main Menu** from the world.

The [Phase 4 report](docs/PHASE_4.md) describes rewards, collision changes, tests, the Android build and the planned levels.

| Action | Control |
| --- | --- |
| Move, walk, sprint | WASD, Option, Shift |
| Jump, crouch, dodge | Space, C, V |
| Interact, suit pulse | E, Q |
| Aim, fire | Right mouse, left mouse |
| Equip, reload | 1–3, R |
| Settings and pause, fullscreen | F2, F11 |

## Phase 3I · Vehicle animation and driving

Raven now mounts and rides the **Kestrel** with hands and feet attached to the bike's controls. The **Bastion** has a seated driver pose and animated steering. Both vehicles use rotating source tire geometry, visual suspension, brake lights and a blended, collision-aware camera handoff. The Floodline signs face the approaching road. See the [Phase 3I report](docs/PHASE_3I.md) for results and limitations.


Find the **Meridian Motor Pool** beyond Meridian Market's north gate. The **Kestrel Motorcycle** and **Bastion Armored SUV** are parked beside the north road. Press **E** to enter or exit once stopped, **W** to accelerate, **S** to brake or reverse, **A / D** to steer, and **Space** for the handbrake. Move the mouse to orbit the driving camera and press **R** to recover at a service bay. **M** opens the map. Android shows dedicated driving buttons in vehicle mode.

Run Vehicle Practice to try both vehicles immediately.

```sh
"$godot_bin" --path "$HOME/Desktop/ECHOCITY-GODOT-PROTOTYPE" -- --vehicle-practice
```

Park beside Bastion Freightworks and collect a relief shipment. Deliver it in the same vehicle at Glassline's service bay to earn a cyan fleet livery and two repair parts. See the [Phase 3H report](docs/PHASE_3H.md) for implementation, regression results, and limitations.

## Phase 3G

The open city continues beyond Meridian Market's north gate and across Lantern Court's north pedestrian route. Visit **Bastion Freightworks**, **Floodline Pump Station**, and **Glassline Research Annex** for dispatch logs, locked reserve rooms and recovery stations. Two bridges connect the riverbanks. The signed Floodline culvert is a separate walk-through link under the service promenade. Follow the transit spine north to Ashwood.

**M** opens the city map. Drag to pan, scroll or use **+ / −** to zoom, click or tap land to pin a location, and right-click to clear it on desktop. Discovered cells and the pin are saved. The map and travel footprint are described in the [Phase 3G report](docs/PHASE_3G.md).

## Phase 3F

Follow **Signal Trace** from the Relay safehouse patch bay to Meridian's Noctiluca repeater and Lantern Court's roof. Press **J** to toggle mission tracking and **H** to spend an emergency field cell after earning the reward. **M** opens the city map, and tracked objectives include distance. Windowed and fullscreen controls remain available.

To test both robots immediately, use `"$godot_bin" --path "$HOME/Desktop/ECHOCITY-GODOT-PROTOTYPE" -- --enemy-practice`. Press **T** to switch between Sentinel and Watcher. Walk into the marked street approach to see attack warnings, break line of sight to observe search, use **Q** or **3** for disabling effects, and use **E** at the armory to refill or reset a defeated unit. The range uses an isolated session and the robot attacks there are harmless.

See the [Phase 3F report](docs/PHASE_3F.md) for the audit, AI architecture, art sources, route and performance.

## Explore the districts

From Relay Exchange, follow the north gate to **Meridian Market** or the west pedestrian passage to **Lantern Court**. Market Walk connects the districts directly. **M** opens the city map, **F6** cycles clear, rain, and fog, and **E** activates checkpoints and mission devices. Android exposes the map in its action row and weather in settings.

In **Last Dispatch**, take the backup fuse, restore the Depot panel, and recover the archive upstairs. In **Shelter Signal**, find the apartment key, unlock the shelter, and descend for the supplies. Both missions can be played before or after Operation Blackout. See the [Phase 3 report](docs/PHASE_3.md) for the map scope, audit, assets, performance and test evidence.

## Test all weapons immediately

Run `"$godot_bin" --path "$HOME/Desktop/ECHOCITY-GODOT-PROTOTYPE" -- --practice` for an isolated session with all three weapons. Face the street from spawn and aim at the moving Sentinel. Press **1–3** to equip, **right mouse** to aim, **left mouse** to fire, and **R** to reload. Approach the display rack beside the uplink and press **E** to view stats, refill, and reset a defeated target. Practice never loads or writes the campaign save.

For campaign play, complete Dead Channel, then take the illuminated ECHO-X1 from the equipment rack next to the dispatch terminal. The pickup equips ECHO-X1 and issues the other two weapons. Read the dispatch on the roof via the rear service ramp to unlock the hidden alley supply room.

See the [Phase 2B report](docs/PHASE_2B.md) for the boundary and weapon repairs. The [Phase 2 report](docs/PHASE_2.md) covers the earlier Operation Blackout build. The [Phase 1 report](docs/PHASE_1.md) describes the original slice. [Asset notices](assets/Prototype-LICENSE.txt) cover commercial-use permissions. Godot development is on `codex/godot-phase-1`.

## Headless verification

Run the seated-rig regression from Terminal.

```sh
"$godot_bin" --headless --path "$HOME/Desktop/ECHOCITY-GODOT-PROTOTYPE" --fixed-fps 60 --quit-after 1300 --log-file /tmp/echocity-rider.log --script res://tools/rider_regression.gd -- --vehicle-practice
```

```sh
project="$HOME/Desktop/ECHOCITY-GODOT-PROTOTYPE"
"$godot_bin" --headless --path "$project" --fixed-fps 60 --quit-after 3600 --log-file /tmp/echocity-smoke.log -- --smoke
"$godot_bin" --headless --path "$project" --fixed-fps 60 --quit-after 3600 --log-file /tmp/echocity-combat.log -- --combat-smoke
"$godot_bin" --headless --path "$project" --fixed-fps 60 --quit-after 3600 --log-file /tmp/echocity-district.log -- --district-smoke
"$godot_bin" --headless --path "$project" --fixed-fps 60 --quit-after 3600 --log-file /tmp/echocity-practice.log -- --practice-smoke
"$godot_bin" --headless --path "$project" --fixed-fps 60 --quit-after 5300 --log-file /tmp/echocity-city.log -- --city-smoke --threaded-city
"$godot_bin" --headless --path "$project" --fixed-fps 60 --quit-after 5300 --log-file /tmp/echocity-trace.log -- --trace-smoke
"$godot_bin" --headless --path "$project" --fixed-fps 60 --quit-after 1300 --log-file /tmp/echocity-enemies.log --script res://tools/enemy_regression.gd
"$godot_bin" --headless --path "$project" --fixed-fps 60 --quit-after 12000 --log-file /tmp/echocity-expanse.log -- --wide-smoke --threaded-city
"$godot_bin" --headless --path "$project" --fixed-fps 60 --quit-after 34000 --log-file /tmp/echocity-expanse-stress.log -- --wide-smoke --wide-profile --threaded-city
"$godot_bin" --headless --path "$project" --fixed-fps 60 --quit-after 11000 --log-file /tmp/echocity-vehicles.log -- --vehicle-smoke --threaded-city
```

On a fresh checkout, first import the project with Godot 4.7 using `--headless --editor --path "$project" --import`. To export after configuring the SDK and Godot templates, use `--headless --editor --path "$project" --export-debug "Android Evaluation" /tmp/echocity-phase3h.apk`. The 0.5.1 debug build uses the evaluation application ID `com.namangoyal.echocity.evaluation`.
