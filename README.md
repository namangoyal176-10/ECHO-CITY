# ECHO CITY — Relay Exchange, Phase 1

**Dead Channel** is the first mission in the separate Godot 4.7 project. Scout the Exchange, recover its hidden relay cell, use a pulse to interrupt the Watcher, and restore the uplink to increase pulse capacity.

## Launch on macOS

```sh
godot_bin="$HOME/Documents/Codex/2026-12-14/set-up-my-existing-echocity-folder/tools/Godot-4.7/Godot.app/Contents/MacOS/Godot"
"$godot_bin" --path "$HOME/Desktop/ECHOCITY-GODOT-PROTOTYPE"
```

If using another Godot 4.7 installation, substitute its executable. Open `project.godot` in the editor and press **F5** to launch the same gameplay scene. **WASD** moves, **Option** walks, **Shift** sprints, **Space** jumps, **C** crouches, **E** interacts, **Q** pulses, and **F2** opens settings.

The [Phase 1 report](docs/PHASE_1.md) describes architecture, art and licensing, testing, controls and remaining work. The original evaluation is preserved in the local Git branch `prototype-baseline`. Commercial candidate development is on `codex/godot-phase-1`.

## Headless verification

```sh
"$godot_bin" --headless --path "$HOME/Desktop/ECHOCITY-GODOT-PROTOTYPE" \
  --fixed-fps 60 --log-file /tmp/echocity-phase1-smoke.log -- --smoke
```

The Android Evaluation export retains its separate evaluation app ID. Export through the Godot editor or pass `--headless --export-debug "Android Evaluation" /tmp/echocity-phase1.apk` after importing the assets and setting up the Android SDK and Godot 4.7 export template.
