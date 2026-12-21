# ECHO CITY · Phase 6 · 0.8.0

## Art audit and implementation

The previous Raven already had a rigged, UV-mapped humanoid mesh, pre-authored walk/run and working normal and roughness maps. The flat look came from the heavy recolor, uniform material response, simple surrounding shapes and lighting. It did not warrant discarding the character rig, vehicle sockets or pose library. Phase 6 gives that same source mesh new material grades, a cyan emissive helmet mask and a wider optics pattern. The four armor finishes, three visor colors and two optics patterns save in a separate `Appearance` section. Older profiles default to Obsidian and ice cyan. Optics variants use the same helmet geometry.

The three fictional energy weapons had stock-like shapes and brightly colored surface accents. They now use textured Quaternius rifle, pistol and long-form meshes, dark-metal palettes and small status lights. Each has a separately fitted hand position and muzzle. World pickups, the menu and the equipped model share mesh and material resources. Walk, run and sprint cycle playback follows speed more smoothly, with shorter blends for land, fire and hit reactions. Existing walk/run clips, authored pose tracks, weapon hand IK and seated vehicle poses remain in use.

The Relay Exchange visual gate added recessed modules, canopies, relief and service signs, utility lighting, cargo and worn asphalt. The material family extends to the major streamed roads. The city uses cooler ambient and directional light with warmer fixtures, an HDR night panorama on Balanced and High, mist, filmic tone mapping, glow and scoped shadows. The Compatibility renderer uses the procedural sky. The wider city adds service equipment at existing frontages and wind-animated pines and ferns. Its districts retain their existing buildings and road network. Ferns are decorative. Tree collisions use the existing solid trunks and rock collision remains active.

Watcher uses EyeDrone, Sentinel and Hunter share QuadShell with different finishes, and the Guardian has its own Trilobite rig. Their source animations cover idle, attacks and available movement or shutdown. The Guardian adds a containment warning banner and pulsing danger areas using the existing attack geometry, timing and damage rules.

The gameplay HUD reserves the minimap's space and wraps objectives and prompts. The armory uses one nearby depth-tested rack label and shows the issue label only during the pickup. Campaign headings fade after entry. Results use the existing objectives and rewards with a short panel transition. Level Selection groups the name, status, difficulty and reward into cards. Armory, Suit Customization and Vehicle Garage have isolated 3D previews. The menu illustration is original art for this project.

## Source assets and import

| Area | Source and rights | Use in the build |
| --- | --- | --- |
| Raven | [Grab3D Space Marine](https://grab3d.com/models/characters/space-marine/), CC0 1.0 | Existing 38,998-triangle rig, UVs, normal and metallic/roughness maps. Four new derived albedo grades and two emissive masks. |
| Weapons, robots, machinery | [Quaternius Sci-Fi Essentials Kit Standard](https://quaternius.com/packs/scifiessentialskit), CC0 1.0 | Gun_Rifle, Gun_Pistol, Gun_Sniper, Enemy_EyeDrone, Enemy_QuadShell, Enemy_Trilobite, Prop_Crate_Tarp, Prop_Locker. |
| Vegetation | [Quaternius Stylized Nature MegaKit Standard](https://quaternius.com/packs/stylizednaturemegakit.html), CC0 1.0 | Pine_1, Pine_3 and Fern_1 at close range. The existing [Kenney Pine Default A](https://kenney.nl/assets/nature-kit), CC0 1.0, supplies the distance and Low model. |
| Road | [Poly Haven Asphalt 03](https://polyhaven.com/a/asphalt_03), CC0 1.0 | 1K diffuse, OpenGL normal and packed AO/roughness/metallic maps. |
| Sky | [Poly Haven Kloppenheim 02](https://polyhaven.com/a/kloppenheim_02), CC0 1.0 | 1K HDR night panorama by Greg Zaal. |
| Menu | Original ECHO CITY ImageGen illustration | Menu background, shipped with the project under its MIT terms to the extent applicable. |

See [asset notices](../assets/Prototype-LICENSE.txt) and the original license files in `assets/art6`. A pinned public archive of the Standard packs supplied the published glTF and textures. The project-local GLB packer preserved skinning and clip data, kept cutout alpha and downsized shared maps to 1K. Godot generates mesh LODs and shadow meshes on import, and GPU-compresses surface textures for desktop and mobile. MultiMesh batches separate detailed pines from distant silhouettes. Only close groves get ferns.

Blender was unavailable to the runner. The official macOS disk image could not be mounted, so this pass used the source glTF assets and Godot's GLB import. For a Blender skinning pass, download the credited Standard archives, place the .gltf, .bin and maps together, then use **File → Import → glTF 2.0**. Preserve the armature and actions when exporting **glTF Binary (.glb)**. In Godot's advanced import, keep animations and mesh LODs enabled. Before replacing the Raven GLB, match the existing right/left hand names, root orientation and scale, and recheck both vehicle rigs.

## Verification and launch

Godot 4.7 imported the project and all 19 headless scenarios passed on macOS. It covers all ten story levels, both Escape Protocol vehicles, Free Roam streaming and collision, combat, AI, vehicle mounts, saves and replay isolation, plus the Phase 6 material, asset, socket, menu and customization checks. The streamed-route test reached eleven resident chunks with zero sampled road-floor faults. Headless tests verify game rules and scene data. Both graphical launches aborted in this session, so the final look, visual clipping and rendered FPS need a hands-on check. The signed Android build is an upgrade for the Phase 5 evaluation package. There was no physical device playtest for this pass.

The benchmark is the median of three fixed-step, 1,800-physics-tick runs per revision on the same Mac and Godot binary. Phase 5 (`396ee3c`) used **1.61 CPU seconds / 395.64 MiB peak RSS**. Phase 6 used **1.59 CPU seconds / 394.41 MiB peak RSS**. These differences are within the variation across runs. The measurements do not establish a rendered FPS or GPU-memory improvement. The previously observed 60 FPS came from the user's Phase 5 graphical run.

Android version **0.8.0** (version code **13**) targets SDK 36 and arm64-v8a. The APK keeps `com.namangoyal.echocity.evaluation.phase3i`, matches the Phase 5 signing certificate, and passed APK signature and 16 KiB alignment checks.

```sh
"$HOME/Documents/Codex/2026-12-14/set-up-my-existing-echocity-folder/tools/Godot-4.7/Godot.app/Contents/MacOS/Godot" \
  --path "$HOME/Desktop/ECHOCITY-GODOT-PROTOTYPE"
```

1. Open **Armory → Suit Customization**. Preview an available finish, set it and re-open the game to confirm it applies. Check **Armory** and **Vehicle Garage** previews at different window widths.
2. In **Practice Mode → Weapons Range**, equip each weapon, aim and reload, then walk, crouch and sprint. Check hand contact, barrel placement, reload clipping and the rack label at different distances.
3. Take the Relay Exchange front and rear exits. Compare Low, Balanced and High. Follow the transit spine to Ashwood, stop near several trees, then drive past them to check vegetation transitions.
4. Play **Level 10** from an unlocked profile. Check the entry banner, each warning pattern and the exposed cyan core. Finish the level to review the chapter panel.
5. Compare rendered FPS on the same route, window size, graphics preset and hardware. Repeat on the Android evaluation build.

The pass retains Raven’s source mesh. It does not deliver a newly sculpted hero, replacement animation library, motion capture, terrain-wide foot IK, voiced cutscenes, or bespoke architecture for every district. It does not establish that visible foot sliding or all clipping are gone.
