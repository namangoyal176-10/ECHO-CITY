# Step 1C — Native 3D foundation

This page records the Step 1C baseline. See the [Step 1D guide](ECHO_CITY_STEP_1D.md) for current controls, rendering, and audio.

EchoCity is an Apple-silicon macOS prototype built as a native executable. It extends the LambdaEngine2D application and ECS with a separate 3D module. The existing 2D render, input, and physics targets retain their APIs and build settings. The project uses the pinned, patched raylib 6.0 already used by the 2D engine.

## Architecture

| Target or layer | Responsibilities |
| --- | --- |
| `lam_three` | Renderer-independent right-handed coordinates (`+Y` up, `-Z` forward at zero yaw), `Transform3D`, triangle vertices and unit meshes, AABB sweeps, fixed-step character motion, and perspective camera placement. |
| `lam_three_rl` | Owns a native renderer that reads ECS mesh components and submits textured triangles through raylib's rlgl batch. It reuses upstream's `PlatformPlugin` for the window, drawing lifecycle, and swap. |
| `EchoCity` | Builds the procedural district, registers game systems, translates desktop controls into character input, and draws the HUD. The desktop adapter is the only source of keyboard and mouse state. |
| CMake | `LAM_BUILD_3D` enables the foundation and executable when the repository is the top-level project. Configure with `-DLAM_BUILD_3D=OFF` for a 2D-only build. |

Scene units are metres. `Transform3D` holds position, Euler rotation (radians, applied X then Y then Z), and positive scale. Meshes are reusable CPU-side triangle lists with normals and UVs. Opaque geometry renders with depth testing and a perspective projection. A material holds a tint, optional texture handle, UV repeat factor, and emissive weight. The renderer applies directional diffuse lighting, ambient light, and distance fog. It owns generated or file-backed textures, caches them by name or path, and unloads them before the window closes. Missing texture handles fall back to raylib's white texture.

The city and placeholder character are built from original procedural geometry. The pavement texture is generated at runtime, and the HUD uses raylib's built-in font under raylib's existing license. The repository retains the upstream MIT [license](../LICENSE) and [third-party notices](../THIRD_PARTY.md).

### Update and render order

1. **FrameBegin.** Read desktop buttons and mouse deltas. Latch a jump press until a simulation tick can consume it. Pause ticks and release capture on Escape or focus loss.
2. **Physics.** At the app's fixed 60 Hz rate, integrate gravity, apply normalized local movement, and sweep the character against static AABBs. A sweep clips movement on each axis so the character can slide along walls. Crouch reduces the body height and clearance checks prevent standing under low obstacles.
3. **Update.** Interpolate player position for render frames and solve the camera. First-person places the eye on the character. Third-person clips the shoulder camera along the camera path to avoid static obstacles.
4. **Render and RenderUI.** Draw the city, then the FPS counter and optional diagnostics. Simulation state is independent of the display rate.

The `CharacterInput` and yaw parameters are the boundary for future touch, bots, and network inputs. Character simulation and static geometry can run without raylib. A later authoritative server can take tick-stamped input and own the canonical world state. This milestone does not establish cross-platform float determinism or provide network serialization.

### Game-side security

EchoCity runs security perception, navigation, and damage on the fixed simulation tick. Its
procedural robot rigs use the existing 3D mesh instances during presentation. Sensor queries
use the same city collision data as movement. The rules and authored roster live in the game
target alongside the mission code. See the [Step 1G architecture and playtest guide](ECHO_CITY_STEP_1G.md).

### Echo Vision surface pass

A game-provided surface pulse adds a GLSL shell to the opaque native 3D pass during scanning.
The game draws bounded geometry edges and typed markers independently of shader support.
See the [Step 1H shader and scan architecture](ECHO_CITY_STEP_1H.md).

## What is in the district

The prototype has 15 procedural towers, two intersecting roads, lit curbs and lamps, cyan and violet architectural accents, barriers, a low overhead obstacle, and a placeholder humanoid. Fog and directional shading evoke a night scene. F1 shows position, tick number, stance, grounding, mesh counts, triangle counts, and the world origin axes. The FPS counter stays visible.

Collision covers a single kinematic character against static boxes. The prototype has no slopes, stepping, dynamic rigid bodies, or general mesh collision. The graphics are opaque and batched with CPU-transformed vertices. Emissive colors represent neon without dynamic light casting, shadows, or a bloom pass. There is no model importer, rigged animation, or audio in this prototype. See the [development roadmap](ROADMAP.md) for follow-on work.

## Run and verify

Use the Terminal app from the Mac's logged-in desktop session and run these commands from the ECHOCITY root.

```sh
cmake --preset release
cmake --build --preset release --parallel 2
./build/release/games/echocity/EchoCity
```

A finite on-screen run exercises scripted movement and camera switching. Omit the flags for manual control.

```sh
./build/release/games/echocity/EchoCity --step --smoke --frames 180
```

Run the original graphical examples from the same directory.

```sh
./build/release/examples/basics/01_skeleton/skeleton_demo
./build/release/examples/games/06_platformer/platformer
ctest --preset release -L gpu --timeout 60 --output-on-failure
```

During automation, the original skeleton and EchoCity both reach raylib's GLFW platform initialization before macOS reports a connection error for `com.apple.hiservices-xpcservice`. A bounded launch distinguishes a stall at platform startup from a crash in the city or input systems. A successful desktop launch must show a raylib OpenGL initialization message and render the scene. The headless tests do not establish either result. For a manual check, look around, move toward the cyan road barrier, jump, crouch, switch cameras twice, toggle F1, and use Escape to release and recapture the mouse.

Use these commands in a shell without native window access.

```sh
ctest --preset release -LE 'gpu|bench' --output-on-failure
ctest --preset release -L bench --output-on-failure
./build/release/games/echocity/EchoCity --headless --smoke --frames 180
```

The headless smoke requires populated scene geometry, a stop at a barrier, a jump and landing, a crouch, and both camera poses across 180 simulation ticks.

## Step 3F integrations

`journal.cpp` translates the existing expedition stages into one tracked HUD
objective, map marker, and distance. The authored Blackout Relay route uses the
shared collision grid, door, Echo scan, checkpoint, and inventory paths. Save
version 4 adds the tracked mission and migrates versions 1 through 3, preserving
their stage and pickup bits.

The ECHO CITY rig opts into adaptive shoulder clearance. It checks an alternate
shoulder and the central boom when the current boom is obstructed and clips the
interpolated camera position against solid geometry. `RavenPose` supplies
presentation inputs to the procedural character and is the handoff for later
rigged models. The streamed world uses the same mesh and texture cache with
lightweight street decals, fixed geometry budgets, and reduced detail on Low.
See the [Step 3F report](ECHO_CITY_STEP_3F.md) for the route and verification.

## Step 4 character rendering

The game embeds one self-contained GLB in the native executable or shared library.
The CPU loader validates the joint hierarchy, inverse binds, indexed vertex weights,
and linear or stepped animation tracks. An animation instance samples the immutable
clip data, blends locomotion transitions, layers game events over the base pose,
and updates the existing renderer's stable mesh handles. Character movement and
collision stay fixed-step. Suit preferences use a separate versioned file.

The animation bridge accepts named clips and a rig definition. Raven binds the
common locomotion and gesture channels. The roster declares future ability
profiles and the common rig contract. Those profiles can bind later attack or
ability clips without introducing weapon simulation into the character renderer.
See the [Step 4 guide](ECHO_CITY_STEP_4.md) for the asset and testing workflow.

## Step 7F asset and rendering pipeline

ECHO CITY now reads indexed, validated, self-contained GLBs for rigid and skinned content. It resolves node transforms for rigid meshes and accepts multiple mesh/material surfaces on one shared skin. Embedded JPEG or PNG images upload through the engine texture cache. Material records carry base color, emission strength, metallic, roughness and optional normal and packed occlusion/roughness/metallic maps. The showcase compiles these small payloads into the native executable to keep desktop and Android loading identical.

The loader rejects unsupported animation interpolation, external image files and skin hierarchies outside the bounded subset. Blend and skin work stays on the native CPU. Raven keeps stable mutable mesh handles. Robots share sampled meshes and reduce pose update frequency with distance. Rigid props share one imported mesh bank and texture atlas. Renderer frustum/range culling and Low-detail filtering remain active. Material relief uses a GL 3.3 or GLES 3.0 derivative shader; basic textures and CPU lighting render when the shader is unavailable. The source builder is `tools/pack_showcase.py`.

The fixed-step world and existing 2D renderer remain separate from this path. For quality tiers, art assets and test starts, see the [Step 7F report](ECHO_CITY_STEP_7F.md).
