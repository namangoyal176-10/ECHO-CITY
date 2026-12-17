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

See the [Phase 2 report](docs/PHASE_2.md) for verification, limitations, and art and performance notes. The [Phase 1 report](docs/PHASE_1.md) describes the original slice. [Asset notices](assets/Prototype-LICENSE.txt) cover commercial-use permissions. Godot development is on `codex/godot-phase-1`.

## Headless verification

```sh
project="$HOME/Desktop/ECHOCITY-GODOT-PROTOTYPE"
"$godot_bin" --headless --path "$project" --fixed-fps 60 --quit-after 3600 --log-file /tmp/echocity-smoke.log -- --smoke
"$godot_bin" --headless --path "$project" --fixed-fps 60 --quit-after 3600 --log-file /tmp/echocity-combat.log -- --combat-smoke
```

On a fresh checkout, first import the project with Godot 4.7 using `--headless --editor --path "$project" --import`. To export after configuring the SDK and Godot templates, use `--headless --editor --path "$project" --export-debug "Android Evaluation" /tmp/echocity-phase2.apk`. The debug build uses the evaluation application ID `com.namangoyal.echocity.evaluation`.
