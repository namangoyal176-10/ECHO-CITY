# Third-party code

No third-party source is stored in this repository. CMake downloads each library at configure time
and checks it against a pinned SHA-256 (`cmake/LamDependencies.cmake`); a changed upload or a moved
tag fails the configure.

| Library | Version | Licence | Used for | Linked into |
|---|---|---|---|---|
| [raylib](https://www.raylib.com) | 6.0 (commit `dbc56a87`), with `cmake/patches/raylib-6.0.patch` | zlib/libpng | window, input devices, OpenGL drawing, audio device | private linkage in `lam_platform`, `lam_render_rl`, `lam_input_rl`, `lam_audio_rl`, `lam_three_rl`, and the `EchoCity` desktop adapter |
| [nlohmann/json](https://github.com/nlohmann/json) | 3.12.0 | MIT | reading and writing JSON | `lam_core` only, PRIVATE (`src/core/data.cpp`) |
| [doctest](https://github.com/doctest/doctest) | 2.5.3 | MIT | unit tests | test executables only (`LAM_BUILD_TESTS`) |

raylib compiles in its own bundled libraries (GLFW, glad, stb, miniaudio, dr_libs, qoi/qoa and
others); their licences are in raylib's `src/external/` folder. The engine switches off raylib's
`SUPPORT_MODULE_RMODELS`, `SUPPORT_CAMERA_SYSTEM`, `SUPPORT_SCREEN_CAPTURE` and
`SUPPORT_AUTOMATION_EVENTS`.

## The raylib patch

`cmake/patches/raylib-6.0.patch` carries three fixes, each described at the top of the file:

1. Upstream fix 7ee0b08 (raylib PR #6040): an Android activity destroyed while unfocused no longer
   leaves the game thread blocked.
2. An OpenGL ES 3 build asks EGL for an ES 3 context (raylib 6.0 always asks for 2).
3. Upstream fix 1893226 (raylib PR #6039): `CloseAudioDevice()` no longer destroys the mixing mutex
   while the device's callback thread can still lock it.

The patch is hash-checked too: update `LAM_RAYLIB_PATCH_SHA256` after editing it.

## Offline builds

Pass `-DLAM_DEPS_DIR=<folder>` holding the archives under the file names used in
`cmake/LamDependencies.cmake` (`dbc56a87da87d973a9c5baa4e7438a9d20121d28.tar.gz`, `json.tar.xz`,
`doctest-v2.5.3.tar.gz`). Hashes are still checked.

## Example assets

The example games, demos and templates generate their art, maps and sounds with small Python
scripts (standard library only), in `tools/` or next to a demo's `main.cpp`. The sprites, levels,
sounds and music of Pathar, Lantern Run and Apple Trail were made by the engine's author. No
third-party asset packs or fonts are used; text uses the engine's built-in 6x8 pixel font.

EchoCity generates its city geometry, pavement and facade textures, sign glyphs, and
shadow masks in `games/echocity/art.cpp` and the adjoining scene code. The background score,
area loops, weather, foley, machinery, and interface effects are original procedural synthesis
in `games/echocity/soundscape.cpp`, covered by this repository's MIT license. Its HUD uses raylib's
built-in font. No asset packs, recordings, or additional audio libraries are required.

Step 1F interiors, furniture, laboratory props, signage, and pickups use original procedural
geometry in `games/echocity/interior_city.cpp` and the existing generated textures. The lift,
terminal, collection, clearance, footsteps, and indoor ventilation effects are synthesized in
`games/echocity/soundscape.cpp`. They introduce no new third-party assets or licenses.

Step 1G's Sentinel, Watcher and Hunter models use shared procedural meshes posed in
`games/echocity/crew.cpp`. Robot steps, motors, scanning, alerts, strikes, hit feedback and the
suspense cue are original synthesis in `games/echocity/soundscape.cpp`. No external models,
soundtracks or samples are required.

Step 1H's sonar sweeps, alert response, resource and hidden-route discoveries, low-energy,
ready and shutdown cues are original synthesis in `games/echocity/soundscape.cpp`.
The Rainline extension uses the project's procedural geometry and existing generated textures.

## Step 4 Raven model and glTF loader

Raven's armored model, joint weights, material palettes, two helmet crowns and
18 clips are original to ECHO CITY. See the [asset record](docs/ECHO_CITY_STEP_4.md#asset-record).
The runtime GLB reader compiles the cgltf header shipped with the pinned raylib
source. cgltf is used under the MIT license. Blender is an optional authoring
tool and is not distributed with the game.

### cgltf MIT notice

Copyright (c) 2018-2021 Johannes Kuhlmann

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.


## Original ECHO CITY assets

The Step 6 robot shells, actuators, ducted fans, articulated poses, and Signal
Heights yard geometry are authored in the ECHO CITY source tree. The robot
shutdown, restart, Stalker step, Hunter charge, and pulse sounds are synthesized
in `games/echocity/soundscape.cpp`. They use the repository’s MIT license.
This step adds no third-party models, textures, sound recordings, or libraries.


Step 7 weapon meshes use original low-poly parts in `games/echocity/weapons_view.cpp`.
Raven’s new animation clips are generated by `tools/author_raven.py`.
The combat sound cues are synthesized in `games/echocity/soundscape.cpp`.
Weapon geometry, effects, animation data and sounds use the repository’s MIT license.

## Step 7F showcase assets

| Shipped assets | Creator and source | Changes |
| --- | --- | --- |
| Raven, Sentinel, Watcher, Hunter and Stalker geometry and source animation clips | Quaternius. [Cyberpunk Game Kit](https://quaternius.com/packs/cyberpunkgamekit.html) · [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) | Packed as embedded GLBs. Recolored shells and optics. Used selected authored clips, mapped the existing Raven animation contract, and fitted original ECHO CITY visor and boot components. Removed the kit sword. |
| Space Truck, Cargo, Structure, Garage, Wind Turbine and Containers | Kay Lousberg. [KayKit Space Base Bits 1.0, source revision](https://github.com/KayKit-Game-Assets/KayKit-Space-Base-Bits-1.0/tree/6dfbcac9927d06283752c4defd4882cfe0d29666) · [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) | Selected the glTF models, embedded the shared texture atlas and combined their parts with ECHO CITY street and lobby dressing. |
| Asphalt Floor | eye-candy.xyz, Poly Haven. [Asset](https://polyhaven.com/a/asphalt_floor) · [CC0 1.0](https://polyhaven.com/license) | Resized albedo and supplied material maps to 512px JPEG tiles. |
| Worn Concrete Floor | Dimitrios Savva, Poly Haven. [Asset](https://polyhaven.com/a/worn_concrete_floor) · [CC0 1.0](https://polyhaven.com/license) | Resized albedo and supplied material maps to 512px JPEG tiles. |
| Metal Plate | Rob Tuytel, Poly Haven. [Asset](https://polyhaven.com/a/metal_plate) · [CC0 1.0](https://polyhaven.com/license) | Resized maps, reused the albedo and normal on Raven, and used the tiles for props and weapon housings. |
| Plastered Wall | Amal Kumar, Poly Haven. [Asset](https://polyhaven.com/a/plastered_wall) · [CC0 1.0](https://polyhaven.com/license) | Resized albedo and supplied material maps to 512px JPEG tiles. |
| Meridian transit poster | Generated for ECHO CITY with OpenAI ImageGen using original project names and art direction. | Cropped and resized to a 768 × 384 JPEG for the in-world advertisement. Provided with the project under its MIT terms to the extent applicable. |
| Revised audio, HUD, weapon shells, socket bridge and showcase dressing | Original ECHO CITY source. | Procedural synthesis and original code under the repository MIT license. |

The CC0 source assets permit modification, redistribution and commercial use without requiring attribution. This record retains credit and provenance. The project’s MIT license and existing engine and dependency notices continue to apply.
