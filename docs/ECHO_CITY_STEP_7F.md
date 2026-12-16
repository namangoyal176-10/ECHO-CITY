# ECHO CITY 0.7.1 — Meridian showcase

The visual pass covers Meridian Gate and the ground floor of Helix Corporate. Raven, the security roster and the three existing energy weapons use the revised presentation across the current game. World bounds, mission progression, weapon rules, Android touch buttons and existing save locations are retained.

## Launch and review

```sh
cd ~/Desktop/ECHOCITY
cmake --preset release
cmake --build --preset release --parallel 2
./build/release/games/echocity/EchoCity --showcase
./build/release/games/echocity/EchoCity --helix-showcase
```

Each command starts a separate session. Close the first game before starting the second. Both starts use temporary session progress. Launch without a flag to use the usual save. For the wardrobe and weapon review, use **F3** and **F4** respectively. In the street check the curb, freight truck, barricade and billboard from both views (**V**). In Helix use the existing doors and lighting panel, then look for the reserve cell in the side room. Check camera clearance near the uniform-width corridor and inspect Health and Energy in landscape on Android. Listen at the lobby threshold and test the existing footstep and weapon cues while switching quality presets.

## Implementation

- Raven uses a 25-joint Quaternius suit with original ECHO CITY optical and boot pieces fitted to its rig. The game binds its 35 motion and gesture names. The packer combines authored kit clips with retargeted ECHO CITY traversal and gesture tracks. The animator blends poses and layers upper-body actions. The native right-hand joint drives third-person weapon placement.
- The four robot types display separate imported silhouettes. The game shares pre-skinned frames by type across robots and chooses animated states from existing AI. Pose updates use distance-based cadence. AI movement, alert rules, damage and targets still use the existing simulation.
- The street has material-specific asphalt, worn paving, storefronts, placed freight, utility structures, planter beds and an original evacuation advertisement. The Helix lobby has a textured floor, emergency lighting, metal cladding, packed equipment and a salvage interaction.
- ECHO-X1, INFERNO and THUNDER retain their gameplay and recognizable shapes. Their shells have new surface materials, grip-aligned poses, energy colors and separate synthesized attack sounds. The existing effects and peak limiter are shared.
- The mobile HUD places health and energy in separate columns. The third-person view uses a tighter outdoor field of view, more peripheral visibility indoors and narrower aim framing while retaining the collision-aware camera.
- Low uses the base texture and vertex lighting. Medium adds bounded local light and near-field surface detail when supported. On supported High hardware, the existing Echo compositor also applies a four-tap bloom, lifted tone curve and light grade in the two showcase areas. The wet effect uses texture highlights and existing reflections and contact decals. A whole-world shadow map, screen-space reflections and new AA methods were deferred. The CPU renderer submits transformed triangles to raylib, so broader PBR scenes would benefit from retained GPU buffers and indexed instancing before heavier effects.
- All audio remains original procedural synthesis. Air and ventilation beds, the suspense mix and selected weapon cues were revised. Physical-device audio remains a playback check.

See the [asset credits](../THIRD_PARTY.md#step-7f-showcase-assets), [art direction](ECHO_CITY_ART_DIRECTION.md), and [renderer architecture](ECHO_CITY_3D.md#step-7f-asset-and-rendering-pipeline).

## Asset review

[Offline Raven render](screenshots/echo-city-7f-raven-offline.png) · [Offline Meridian layout render](screenshots/echo-city-7f-meridian-offline.png)

```sh
python3 -m pip install numpy pillow
python3 tools/render_showcase_offline.py games/echocity/assets/showcase /tmp/echo-art-review
```

The software renderer uses the shipped GLB geometry and embedded materials for Raven and imported Meridian props. The street render reconstructs part of the scene from its layout and textures. It cannot validate the in-game camera, animation, lights, shader, UI or performance. Blender’s Python module terminated on this host during initialization.

## Measured performance

Both macOS Release executables ran the same `--headless --step --smoke --include-pose --frames 24000 --mute` route. The median is from seven measured runs per build after one warm-up, alternating order. CPU time includes process setup and animation. RSS is the peak resident set. The window never reached OpenGL initialization on this host, so the comparison provides no frame pacing, GPU timing or device thermal data.

| Measurement | 0.7.0 | 0.7.1 |
| --- | ---: | ---: |
| Process CPU time | 0.521 s | 1.015 s |
| Peak resident set | 10.67 MiB | 38.52 MiB |

The added art costs 0.494 s of CPU across the measured run and 27.84 MiB of peak process memory. The expanded asset data and shared baked robot frames add both residency and startup work. The 0.7.1 combat stress route finished with 1,595 shots, 320 robot hits and 81 reloads in 24,000 ticks. Repeating the visual review on a physical Android device is required to assess memory alongside GPU workloads, audio and input.

## Verification on 16 December 2026

- macOS Release built successfully. All 34 non-GPU CTests and the upstream physics benchmark passed.
- AddressSanitizer and UndefinedBehaviorSanitizer passed the 13 tests labeled `three` with leak detection disabled.
- Android assembled a signed arm64-v8a Debug APK and an unsigned Release AAB. The package check found 16 KiB ELF segment alignment, the APK passed zip alignment and signature verification, and both included the engine and asset notices.
- Baseline and updated desktop launch attempts stalled in GLFW after a macOS HiServices connection error. The two GPU/audio CTests hit the same startup boundary. There was no ADB device attached, so there is no physical Android run or device performance measurement for this revision. The two published images are offline reviews.
