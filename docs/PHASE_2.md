# Relay Exchange · Phase 2 · 0.3.0

Operation Blackout continues Dead Channel in the same playable block. Once the uplink is restored, interact with the armory near the dispatch terminal. Use Raven's suit pulse to break the Sentinel's protection, defeat it, recover the NEXUS module in the east room, and interact at the rear extraction point. The uplink serves as a recovery and resupply point. Progress shares the Phase 1 save and adds new keys. The native C++ game has its own project and save.

## Implementation

- Raven uses the existing rigged and textured Space Marine derivative. The AnimationPlayer retains imported walk and run and uses a faster sprint variant. The pose library adds aim, weapon hold, fire, reload, damage, turn, land and dodge poses. These are procedural and sampled upper-body poses layered with the rig's existing movement. The right-hand attachment follows the skeleton. Dedicated locomotion and combat motion capture, foot IK and hand alignment still need an animation pass.
- The armory uses independently configured cell counts, reserves, range, cadence and damage. ECHO-X1 is the cyan rifle, INFERNO is a short-range orange blaster, and THUNDER briefly disables robots. The weapons use swept projectile collisions and a bounded tracer pool. ECHO-X1 uses an elongated, recolored variant of INFERNO's mesh. THUNDER has a different silhouette. Hold the aim control to shift to the shoulder view. The spring arm limits camera reach at walls.
- The Watcher patrols above the street. The grounded Sentinel uses a rigged model, movement animation, shield, warning, pursuit, stagger and defeat states. The first mission and suit pulse remain playable independently of the weapons.
- Relay Exchange adds a textured interceptor, façade modules, a garage, freight props, interior machinery, destination signage and additional practical lights. The new set dressing preserves the authored front, interior and rear traversal route. The street uses a cooler sky and a less matte road finish. The rendering presets retain mobile settings and make the most expensive effects optional.
- The HUD displays integrity, pulse charges, cooldown, weapon cells and reserve, aim reticle, enemy state and mission context. It retains separate graphics and volume controls, and adds fullscreen and mobile combat controls. Combat fades in a percussion layer, with new original synthesized firing, reload and robot movement sounds.

## Asset pipeline

See [asset notices](../assets/Prototype-LICENSE.txt) for the CC0 source pages and original audio. New GLBs go through Godot's scene importer with generated LODs, shadow meshes and tangent import where applicable. For a future replacement, import the GLB into Blender, inspect skeleton scale, foot anchors and material channels, export a GLB with the rig and named clips, then enable animation and generated LODs in Godot. Inspect Mobile and Compatibility renderers before approving the model. The existing Raven with the new pose layer is the integration rig. A Blender editing pass and a new bespoke Raven model remain open.

## Verification

The scripted Dead Channel regression completed in 707 simulated ticks, with both exits, movement and camera state, an enemy attack, PBR material checks, audio events and the original pulse reward. The Blackout run exercised all three weapons, recorded four projectile hits and one reload, completed rear extraction in 636 Blackout ticks, and checked both missions' progress in a temporary save.

The automated runs have no real display or touch input. The Mac screenshot supplied with the brief is Phase 1. Its 60 FPS display is one observation. Phase 2 graphical quality, animation and grip alignment, camera framing, mixed audio, actual mission duration and touch ergonomics require a hands-on run.

For that run, start from an existing or fresh save, enter through the front shutter, interact at the armory, aim and fire each weapon, pulse the Sentinel, collect NEXUS and exit through the rear. Retrace the route, use the uplink, test F2 and F11, relaunch to check both mission milestones, and repeat on a physical Android device. To request an in-game screenshot on a graphical Mac session, launch with `-- --review-capture`.

## Performance and Android export

Four alternating runs per version exercised the same 1,800-tick Dead Channel benchmark with Godot 4.7 on this arm64 Mac. The table reports medians from process CPU time and peak resident memory.

| Metric | Phase 1 at `8137175` | Phase 2 |
| --- | ---: | ---: |
| Process CPU time | 1.253 s | 1.291 s |
| Peak resident memory | 295.6 MiB | 323.1 MiB |

The first Phase 2 build measured 1.567 s and 411.0 MiB on the same headless workload. Limiting the new JPEG maps to 1024 pixels and enabling mipmapped VRAM compression reduced that cost. These measurements describe headless simulation and resource loading. GPU time, draw calls and playable FPS still need a graphical profile.

The arm64 Android debug export passed signature and 16 KiB ZIP alignment checks. It uses version code 3, version name 0.3.0, target SDK 36 and the existing evaluation application ID and signing certificate. Godot used Android build tools 35.0.0 and the Android inspection tool warned about a missing optional themed icon resource. Physical device testing and Play Store release signing remain pending.
