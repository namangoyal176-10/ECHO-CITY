# ECHO CITY — Relay Exchange

**Dead Channel** and **Operation Blackout** are the connected missions in this Godot 4.7 vertical slice. Restore the Exchange uplink, find the armory, disrupt the Sentinel with Raven's suit pulse, retrieve the NEXUS module, and return through the rear extraction route.

## Launch on macOS

```sh
godot_bin="$HOME/Documents/Codex/2026-12-14/set-up-my-existing-echocity-folder/tools/Godot-4.7/Godot.app/Contents/MacOS/Godot"
"$godot_bin" --path "$HOME/Desktop/ECHOCITY-GODOT-PROTOTYPE"
```

You can also open `project.godot` with Godot 4.7 and press **F5**.

| Action | Control |
| --- | --- |
| Move, walk, sprint | WASD, Option, Shift |
| Jump, crouch, dodge | Space, C, V |
| Interact, suit pulse | E, Q |
| Aim, fire | Right mouse, left mouse |
| Equip, reload | 1–3, R |
| Settings and pause, fullscreen | F2, F11 |

## Explore Phase 3

From Relay Exchange, follow the north gate to **Meridian Market** or the west pedestrian passage to **Lantern Court**. Market Walk connects the districts directly. **M** opens the city map, **F6** cycles clear, rain, and fog, and **E** activates checkpoints and mission devices. Android exposes the map in its action row and weather in settings.

In **Last Dispatch**, take the backup fuse, restore the Depot panel, and recover the archive upstairs. In **Shelter Signal**, find the apartment key, unlock the shelter, and descend for the supplies. Both missions can be played before or after Operation Blackout. See the [Phase 3 report](docs/PHASE_3.md) for the map scope, audit, assets, performance and test evidence.

## Test all weapons immediately

Run `"$godot_bin" --path "$HOME/Desktop/ECHOCITY-GODOT-PROTOTYPE" -- --practice` for an isolated session with all three weapons. Face the street from spawn and aim at the moving Sentinel. Press **1–3** to equip, **right mouse** to aim, **left mouse** to fire, and **R** to reload. Approach the display rack beside the uplink and press **E** to view stats, refill, and reset a defeated target. Practice never loads or writes the campaign save.

For campaign play, complete Dead Channel, then take the illuminated ECHO-X1 from the equipment rack next to the dispatch terminal. The pickup equips ECHO-X1 and issues the other two weapons. Read the dispatch on the roof via the rear service ramp to unlock the hidden alley supply room.

See the [Phase 2B report](docs/PHASE_2B.md) for the boundary and weapon repairs. The [Phase 2 report](docs/PHASE_2.md) covers the earlier Operation Blackout build. The [Phase 1 report](docs/PHASE_1.md) describes the original slice. [Asset notices](assets/Prototype-LICENSE.txt) cover commercial-use permissions. Godot development is on `codex/godot-phase-1`.

## Headless verification

```sh
project="$HOME/Desktop/ECHOCITY-GODOT-PROTOTYPE"
"$godot_bin" --headless --path "$project" --fixed-fps 60 --quit-after 3600 --log-file /tmp/echocity-smoke.log -- --smoke
"$godot_bin" --headless --path "$project" --fixed-fps 60 --quit-after 3600 --log-file /tmp/echocity-combat.log -- --combat-smoke
"$godot_bin" --headless --path "$project" --fixed-fps 60 --quit-after 3600 --log-file /tmp/echocity-district.log -- --district-smoke
"$godot_bin" --headless --path "$project" --fixed-fps 60 --quit-after 3600 --log-file /tmp/echocity-practice.log -- --practice-smoke
"$godot_bin" --headless --path "$project" --fixed-fps 60 --quit-after 5300 --log-file /tmp/echocity-city.log -- --city-smoke --threaded-city
```

On a fresh checkout, first import the project with Godot 4.7 using `--headless --editor --path "$project" --import`. To export after configuring the SDK and Godot templates, use `--headless --editor --path "$project" --export-debug "Android Evaluation" /tmp/echocity-phase3.apk`. The 0.4.0 debug build uses the evaluation application ID `com.namangoyal.echocity.evaluation`.
