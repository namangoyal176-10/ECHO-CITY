# ECHO CITY development roadmap

| Milestone | Scope |
| --- | --- |
| Step 1B — Upstream baseline | Establish the Mac toolchain, preserve upstream provenance, and verify the upstream release build and tests. See the [setup report](ECHO_CITY_SETUP.md). |
| Step 1C — Native 3D foundation | Build the native prototype with separate rendering and simulation targets, player controls, and a headless regression suite. See [the foundation and desktop verification commands](ECHO_CITY_3D.md). |
| Step 1D — Prototype refinement | Build the Meridian district, procedural Raven rig, tuned locomotion, suit health and energy, pause menu, lighting, and environmental audio. See the [Step 1D guide](ECHO_CITY_STEP_1D.md). |
| Step 1E — World expansion and immersive audio | Expand Meridian into interconnected surface and underground districts with checkpoints, discovery, and original zone audio. Verify the reference routes and compare headless workloads. See the [Step 1E guide](ECHO_CITY_STEP_1E.md). |
| Step 1E review | Playtest full desktop rendering, positional audio, navigation, and environmental performance. Review the expanded foundation before Step 2. |
| Step 1F — Interactive interiors | Add five enterable buildings, lift and stair navigation, original indoor cues, persistent exploration, and the Aster Recovery mission. See the [Step 1F guide](ECHO_CITY_STEP_1F.md). |
| Step 1G — Robot security and stealth | Add Sentinel, Watcher, and Hunter patrols, sight and noise detection, melee warnings, suspense audio, and Silent Infiltration. See the [Step 1G guide](ECHO_CITY_STEP_1G.md). |
| Step 1H — Echo Vision and survival | Add upgrade-ready sonar, scan-driven discovery, energy and cooldown, security reactions, and The Forgotten Signal. See the [Step 1H guide](ECHO_CITY_STEP_1H.md). |
| Step 2 — Android compatibility | Add the arm64 NativeActivity package, landscape touch HUD, OpenGL ES shaders, app-private saves and Android CI. See the [Android guide](ECHO_CITY_ANDROID.md). |
| Step 2C — Android stabilization | Repair native touch delivery and lifecycle, improve camera, visibility, audio and mission guidance, and validate the repaired APK on OPPO before advancing. See the [Step 2C report](ECHO_CITY_STEP_2C.md). |
| Step 2E — Android gameplay repair | Preserve mobile button styling; improve touch, camera, audio refill and save handling; add tutorial and isolated practice range. Carry open OPPO acceptance and the 20-minute stability run into the combined Step 3 device test. See the [Step 2E report](ECHO_CITY_STEP_2E.md). |
| Step 3 — Open-world city | Add eight connected districts, streamed geometry and interiors, authored facilities, weather, rewards, and district-aware navigation. Run the combined device milestone check. See the [Step 3 guide](ECHO_CITY_STEP_3.md). |
| Step 3F — Gameplay and visual quality | Detail the existing districts, add Blackout Relay and one tracked mission, and refine camera, procedural characters, and atmosphere. See the [Step 3F guide](ECHO_CITY_STEP_3F.md). |
| Step 4 — Professional 3D characters | Add Raven’s original skinned GLB, animation blends and state transitions, a saved wardrobe, and refined robot presentation. See the [Step 4 guide](ECHO_CITY_STEP_4.md). |
| Step 5 — Advanced movement and suit abilities | Add collision-checked parkour, relay circuits, earnable suit and Echo upgrades, and Above the Silence in Signal Heights. Verify interactive macOS and physical Android play separately from headless tests. See the [Step 5 guide](ECHO_CITY_STEP_5.md). |
| Step 6 — Advanced enemy AI | Add coordinated searches, altitude-aware Watchers, telegraphed Hunter strikes, and a Stalker in The Machine Hunt. See the [Step 6 guide](ECHO_CITY_STEP_6.md). |
| Step 7 — Futuristic weapons and combat | Add three energy weapons, the armory, progression, an isolated range, and Operation Blackout. See the [Step 7 guide](ECHO_CITY_STEP_7.md). |
| Step 7F — Meridian showcase | Review the new Raven, robot roster, Meridian Gate street, and Helix lobby on macOS and a physical Android device before extending the art pass. [Showcase guide](ECHO_CITY_STEP_7F.md). |
| Step 8 — First polished playable district | Polish one connected district and validate its exploration, combat and performance on the supported devices. |
| Offline gameplay | Extend the fixed-tick patrol and detection systems as districts grow. Introduce player combat and futuristic equipment after movement, character and level architecture are verified. |
| Android | Add a touch input adapter, native build and packaging, graphics compatibility checks, and device verification after the desktop foundation is verified. |
| Server-authoritative multiplayer | Define tick-stamped commands, state snapshots, reconciliation and bandwidth budgets. Have the server drive the same simulation systems and validate outcomes. |
