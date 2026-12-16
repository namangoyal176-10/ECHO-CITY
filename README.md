# ECHO CITY — Relay Exchange
Godot 4.7 evaluation project. One street, one enterable room, one Watcher. This folder runs independently of the native game and uses its own Android package ID, `com.namangoyal.echocity.evaluation`.

## Play on macOS

Import this folder’s `project.godot` in the Godot 4.7 project manager and press **F6** with `exchange.tscn` open, or press **F5** from the project. A downloaded and verified Godot 4.7 copy is also available under this Codex workspace’s `tools/Godot-4.7` folder.

```sh
godot_bin="$HOME/Documents/Codex/2026-12-14/set-up-my-existing-echocity-folder/tools/Godot-4.7/Godot.app/Contents/MacOS/Godot"
"$godot_bin" --path "$HOME/Desktop/ECHOCITY-GODOT-PROTOTYPE"
```

- **WASD** moves and **Shift** runs. Mouse movement or right-side touch dragging turns the camera.
- **Q** or **Pulse** briefly disrupts the Watcher when it is in range and visible. The Watcher warns before attacking. Use the truck for cover.
- Walk to the Relay Exchange sign. The shutter opens from either side. Walk to the end of the room, turn around and leave under **Street Exit**.
- On Android, drag the lower left of the screen for movement and swipe the right side for camera control. **Escape** releases the mouse on desktop.

## Verification and technical details

```sh
"$godot_bin" --headless --path "$HOME/Desktop/ECHOCITY-GODOT-PROTOTYPE" --fixed-fps 60 -- --smoke
"$godot_bin" --path "$HOME/Desktop/ECHOCITY-GODOT-PROTOTYPE" -- --review-capture
```

The first command checks a full entry/exit, source walk and run clips, the rig, and the pulse in the actual scene. The second writes `relay-exchange-street.png` and `relay-exchange-lobby.png` in this project if a graphical session starts. The check host ran the first successfully. Its graphical startup exited before capture. No interactive frame rate, phone run or final visual assessment was recorded there.

**Mobile renderer** is the default. To evaluate the fallback before judging visual parity, launch with `--rendering-method gl_compatibility`. The configured Android Evaluation preset uses arm64 and a distinct package ID. The macOS and Android runtimes use the same scene and imported resources.

The main scene assembles part of the street from reusable licensed modules. The scene and controller are intentionally small; there is no campaign progression. For a production port, move set dressing into editable scenes and resources. Use an animation graph with purpose-made idle, turns and traversal clips.

## Asset provenance

The [asset notice](assets/Prototype-LICENSE.txt) includes source links, CC0 licenses and the AI disclosure for the humanoid used in this evaluation. The 300,000-triangle rigged asset was simplified to 38,998 triangles while retaining its 24-joint skin and its two source motion clips. The native game keeps its existing character assets.
