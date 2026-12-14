# ECHO CITY development roadmap

| Milestone | Scope |
| --- | --- |
| Step 1B — Upstream baseline | Establish the Mac toolchain, preserve upstream provenance, and verify the upstream release build and tests. See the [setup report](ECHO_CITY_SETUP.md). |
| Step 1C — Native 3D foundation | Build the native prototype with separate rendering and simulation targets, player controls, and a headless regression suite. See [the foundation and desktop verification commands](ECHO_CITY_3D.md). |
| Step 1D — Prototype refinement | Build the Meridian district, procedural Raven rig, tuned locomotion, suit health and energy, pause menu, lighting, and environmental audio. See the [Step 1D guide](ECHO_CITY_STEP_1D.md). |
| Desktop gameplay foundation | Complete the Step 1D graphical, input, and audio checks. Add data-driven district loading and a level transition contract before expanding content. |
| Rendering and characters | Add an explicit material/shader pass for Echo Vision, resource import and lifetime policies for animated meshes, and presentation hooks for animated characters. |
| Offline gameplay | Build navigation and enemy AI on fixed-tick ECS systems. Introduce combat and futuristic equipment only after movement, character and level architecture are verified. |
| Android | Add a touch input adapter, native build and packaging, graphics compatibility checks, and device verification after the desktop foundation is verified. |
| Server-authoritative multiplayer | Define tick-stamped commands, state snapshots, reconciliation and bandwidth budgets. Have the server drive the same simulation systems and validate outcomes. |
