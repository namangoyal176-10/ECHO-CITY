# ECHO CITY gameplay repair and engine evaluation

## Native repair

The desktop ability label and the health label occupied the same bottom-left area of the window. The repair puts ability and surveillance text into the Echo panel, keeps mission and interaction captions out of the status column, and gives dialog and journal views their own space. Android retains its existing touch buttons and puts ability text in its status panel.

In the expanded Helix level, the front entrance is centered at `(34, 0, 32)` and the rear emergency exit at `(34, 0, 50)`. The pre-repair geometry test crossed both when the doors were opened explicitly. The old showcase traversal test stayed inside the building and missed the dynamic doors entirely. That was a test gap. The exact cause of the reported macOS lock-in could not be reproduced from the straight scripted route alone.

The public doors at the five original facilities now open on approach from either side and stay open around an occupied threshold. They open without power and retain physical collision as their panels rise. Room doors and progression locks still use the existing interaction, access checks and collision. The camera shortens immediately near an obstruction, can move away from a jamb when the pivot is inside clearance padding, and eases outward again. **Escape → Return to checkpoint** restores Raven to the active checkpoint while retaining collected items, inventory and mission progress. Neither the save file path nor its format changed.

To review in a normal macOS session:

```sh
cd ~/Desktop/ECHOCITY
cmake --build --preset release --target EchoCity
./build/release/games/echocity/EchoCity --helix-showcase
```

The showcase starts in the lobby at `z = 47.2` and uses temporary progress. Walk north down the central hall to leave through the main entrance. Re-enter and cross to the opposite end for the emergency exit. Verify both doors at a diagonal, with sprint, at the partially moving panel, and after toggling the lighting switch. Compare third and first person using **V**. Open Pause and use **Return to checkpoint**. Drag the macOS window down to its minimum width and check Health, Energy, the Echo panel, mission text, weapon readout and an interaction prompt together.

The real native loop can be tested with:

```sh
./build/release/games/echocity/EchoCity --headless --step --helix-smoke --frames 1800 --mute
```

## Why Step 7F still looks basic

| Area | What the native implementation does | Consequence |
| --- | --- | --- |
| Character model | Raven uses a stylized Quaternius robot-like frame. The retargeted suit adds boots and a visor. Its major armor panels repeat a shared floor-metal texture, and most material division comes from uniform tint. | There are few authored details where skin, textile, ceramic and brushed metal should respond differently. The shape and finish read as a toy or robot even with a stronger light. |
| GLB and texture import | The GLB reader accepts indexed rigid and single-skin surfaces with embedded PNG/JPEG. It reads the base-color factor and maps, normal map, scalar metallic/roughness and a packed ORM image. Its emission is mostly a scalar derived from the highest emissive component. It lacks the full glTF material implementation, including dedicated emissive-map evaluation and full support for separate occlusion and material extensions. | The texture channels are present for some surfaces. The importer and material path discard or simplify information supplied by a richer asset. |
| Normal and lighting shader | The renderer transforms every triangle on the CPU and supplies vertex lighting and fog. One derivative shader changes the local light response using a normal tile and packed material channels. It only runs on eligible nearby surfaces above Low, with support from the active shader path. | This is texture relief over vertex color. It does not have standard physically based direct or environment response, reflection probes, or per-pixel material lighting everywhere. A supported GPU was unavailable for interactive shader inspection here. |
| Shadows and spatial depth | Native rendering has contact decals, baked-looking accent colors and limited screen effects. It has no shadow-map pass or static lightmap workflow. | Facades, limbs and rooms lack occlusion and cast-shadow cues that show their depth. Brightness changes or stronger bloom cannot supply those cues. |
| Animation | Raven blends 35 named clips using the engine's own CPU skinning and finite state logic. Some source motions were mapped from an earlier prototype rig. Robots use small shared frame banks with distance-based update cadence. | Foot planting, hand alignment and weight transfer need live review. Blending cannot rescue weak source motion or compensate for rig proportion differences. |
| Level design | Much of Meridian is composed of repeated tower volumes. The Step 7F pass improved two areas with decoration while retaining the old layouts. | Repeated silhouettes and broad empty lanes remain visible. Landmarks, sightlines and encounters should be placed as playable scenes. This is a level-design task independent of the renderer. |

## Godot 4.7 comparison

The isolated Relay Exchange evaluation is in `~/Desktop/ECHOCITY-GODOT-PROTOTYPE`. It uses a textured 24-joint humanoid with a 38,998-triangle mesh and source walk/run clips, commercial-use CC0 modules, a textured street and room, a collision-safe opening, a third-person spring arm, a Watcher and a fictional pulse interaction. The humanoid source was AI-assisted and later cleaned in Blender by the source author. It is an evaluation asset. The native game retains its previous art.

| Consideration | Native C++ and raylib | Godot evaluation |
| --- | --- | --- |
| Graphics, materials and lighting | Low overhead for the existing CPU geometry and vertex-light workflow. Every material or lighting upgrade requires engine work and a dedicated content workflow. | Godot imports the textured GLB with normal and metallic/roughness channels, handles lighting on the GPU and provides shadow maps, fog, lightmaps and probes. Mobile and Compatibility differ in effects and light budgets. [Renderer comparison](https://docs.godotengine.org/en/stable/tutorials/rendering/renderers.html) |
| Character and animation | Strong existing motion and event contracts, but custom asset validation, CPU skinning, retarget tooling and coordination. | Built-in Skeleton3D, AnimationPlayer and AnimationTree reduce the engineering needed for blend graphs and authoring. The prototype uses AnimationPlayer blending. It does not validate a complete Raven animation library or foot IK. [3D asset import](https://docs.godotengine.org/en/4.7/tutorials/assets_pipeline/importing_3d_scenes/index.html) |
| Physics and building interactions | Existing collision and fixed-step traversal are exercised by regression tests. Doors and collision are separate state. | CharacterBody3D, AnimatableBody3D and SpringArm3D cover this slice. The door mesh and collider move together. Reproducing the original parkour, elevators and floor navigation requires dedicated parity tests. |
| Enemy AI | Existing perception, noise, cover, patrol, search and combat behavior are substantial. | Godot supplies navigation and scene tools. It does not supply ECHO CITY AI. The prototype Watcher only demonstrates a patrol, charge warning, attack and stun. [Navigation](https://docs.godotengine.org/en/4.7/tutorials/navigation/navigation_introduction_3d.html) |
| Android | Existing arm64 package and touch workflow. Native packaging passed for this repair. | Mobile renderer configured, safe-area controls can be reviewed on the target phone, and the signed isolated arm64 debug export passed package checks. Runtime FPS, heat, shaders and touch ergonomics need phone testing. Compatibility is a fallback to evaluate on older hardware. [Android export](https://docs.godotengine.org/en/4.7/tutorials/export/exporting_for_android.html) |
| Multiplayer | No production networking. Authority, replication and reconciliation would require new engineering. | High-level networking APIs provide a useful future base. They do not prove this game's movement or action synchronization. No multiplayer was implemented. [Godot networking](https://docs.godotengine.org/en/4.7/tutorials/networking/high_level_multiplayer.html) |
| Development and distribution | Existing CMake workflow and MIT notices. The artist-to-engine loop depends heavily on C++. | Scene, material and animation tooling should shorten iteration once content is authored as editable scenes. Godot permits commercial distribution under MIT with notices. Asset and store requirements still apply independently. [Godot license](https://godotengine.org/license/) |

## Reuse without a full port

- **Reuse first.** `echocity_sim` links only the engine's renderer-independent `lam_three` layer. Weapon and ability rules, progression, inventory, mission state machines, audio math, save parsing and serialization are candidates for reuse in a small C++ library. First wrap a pure operation, such as load an existing save and compute an inventory or mission snapshot. Expose plain state and events to Godot, and test against the native fixtures.
- **Adapt.** AI decision state can consume position, line-of-sight, noise and navigation inputs from Godot. Capture a fixed tick and query results as inputs. Reuse weapon damage or cooldown rules without making two engines resolve ray hits or body movement independently. Keep the original save data read-only until a versioned import round-trip is tested.
- **Rebuild in the selected presentation engine.** ECS game startup, renderer and shaders, scene placement, camera and body movement adapter, HUD, platform bridges and the native audio backend are coupled to the original engine. Rigs, meshes, textures and some animation data can be imported when their source license and rig structure permit it.
- **Keep the boundary small.** Use Godot for scenes, collision, lighting, animations, input and authoring. Keep only game rules that earn their maintenance cost behind GDExtension. Build and test separate macOS and Android binaries for the chosen Godot API with godot-cpp. An extension was evaluated architecturally. The current slice uses GDScript and does not ship a C++ bridge. [GDExtension build workflow](https://docs.godotengine.org/en/4.7/tutorials/scripting/cpp/gdextension_cpp_example.html)

**Recommendation.** Keep the repaired native build as the playable reference. Use Godot for the next evaluated vertical slice, because improving the renderer alone would still leave the team building asset, lighting, animation and level-authoring tools. Approve a broader migration only after a short side-by-side play session on macOS and the OPPO verifies art readability, movement feel, one interesting objective loop, save import and stable device frame pacing. A higher-detail asset and better PBR do not establish that the game is enjoyable.

## Verification status

Both interactive renderers were attempted on this host. The native build stalled before GLFW completed initialization. Godot's macOS window process terminated at startup with both Metal and OpenGL, before the capture step. Neither implementation has an in-game screenshot, interactive FPS reading or audio validation from this session. Headless gameplay results and successful Android package checks are separate from interactive validation. No ADB device was present.

| Check | Native repair | Godot evaluation |
| --- | --- | --- |
| Build and regression | macOS Release built. 35 non-GPU CTests, the physics benchmark and 14 non-GPU 3D sanitizer tests passed. | Godot 4.7 imported the scene and assets. The smoke crossed the door in both directions, exercised walk and run, and fired one pulse in 504 ticks. |
| Door and checkpoint | The production-loop smoke crossed the main and rear openings four times total without pressing Use and recovered at a checkpoint. The test retained its inventory. | The same animated body provides the visible door and collision. The GDScript smoke exercised its approach sensor with a real CharacterBody3D. |
| Android | Signed arm64 debug APK and unsigned release bundle built. Package checks, APK alignment and signing passed. | Signed arm64 debug APK exported using the official Godot 4.7 Android debug template with Perfetto support and a separate package ID. APK alignment and signing passed. The system package tool reported an optional default themed-icon resource warning. |

### Headless process measurements

Six alternating measured runs after warm-up on the same Mac. Each test ran 1,800 fixed ticks in its own scene and included process startup. The native run exercised the full city, existing collision and gameplay, and CPU character poses. The prototype run exercised a smaller scene using the Godot editor runtime. These are process-footprint measurements of the current deliverables. They do not compare equivalent rendering workloads or predict frame rate.

| Build | Median process CPU time | Median peak RSS |
| --- | ---: | ---: |
| Native C++ release gameplay | 0.117 s | 38.0 MiB |
| Godot 4.7 evaluation | 1.065 s | 253.0 MiB |

The native game remains the reference for game logic and a smaller headless footprint. The Godot slice is the candidate for the art and authoring workflow. Compare matching scenes at the same resolution and camera route before drawing device performance conclusions.
