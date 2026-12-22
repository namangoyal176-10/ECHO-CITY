# ECHO CITY · Phase 8 · Cockpit and presentation polish

## Bastion cockpit

The 0.9.2 eye point sat close to the steering plane. Mesh rays found a clear centerline and a forward-left ray blocked by opaque chassis at the edge of the windshield. The old dashboard glyphs also extended beyond the instrument panel. Moving the eye back toward the seated head improves the wheel and road framing. At that position, the skinned helmet intersects an unfiltered camera ray about 0.10–0.13 m in front of the eye.

Phase 8 widens the glazing within the existing windshield, reduces its tint, and sets the camera near clip to 0.06 m and vertical field of view to 76°. The eye is fixed relative to the chassis so suspension animation does not shake the camera. In Cockpit, a dedicated render layer excludes the exterior suit while drawing only the existing skinned arms and hands on the same wheel IK. Chase, Close, and the walking camera retain the original body layer. The arms pass is cached locally after first use. Camera changes into and out of the cabin use a short fade. Exterior distance changes still use the spring arm.

The cabin has a smaller instrument display, a separately typeset unit label, a mirror housing and a headliner. The display reads actual speed and drive direction. The Bastion still uses its fixed cabin and its existing exterior mount and dismount paths. The mirror is decorative.

## Character, city and interface

- Raven retains the CC0 humanoid mesh and bone rig. A revised roughness atlas separates the gloves and boots from armor highlights. Gait phase carries across walk, run and sprint clips. Stationary reload animation rate follows the current weapon timer. The camera shortens in more interiors. Existing climbing, aiming, weapon attachment and motorcycle poses remain in use.
- Watcher banks and braces in flight and the impact sparks expand briefly. Guardian has a mechanical trim ring, clearer phase colors, and cached warning geometry. Existing mechanically distinct robot rigs, combat rules, difficulty and damage remain in use.
- Relay crossings, Meridian frontage, and streamed hub entries have clearer markings and signs. Ashwood uses shared tileable soil and normal textures with greater foliage color variation. Clear weather and indoor fog are lighter. Rain and explicit Fog mode remain available. The quality settings retain their different shadow and effects budgets.
- Vehicle speed and status have a dedicated readout, and the suit bars show actual values. The minimap has a north marker and scale, with fewer incidental captions at small size. The pause menu scrolls. Level cards, campaign progress and mission rewards have clearer grouping. Vale provides a short radio line for each existing mission, including the approach to Guardian containment.

The [asset notices](../assets/Prototype-LICENSE.txt) credit the source rigs and original material derivatives.

## Verification and performance

Godot 4.7 imported the project. All **23** local headless scenarios passed, including the ten campaign missions, both vehicles, live combat and the expanded-world routes. The new Phase 8 regression checks forward-left, center, and forward-right windshield rays, camera layer isolation, a live steering grip, restoration after camera changes, dashboard HUD behavior, material loading and the campaign dispatch.

The following are medians of three fixed-step headless runs per revision on the same Mac and Godot build.

| Workload | 0.9.2 CPU / peak process memory | Phase 8 CPU / peak process memory |
| --- | --- | --- |
| 1,800-tick showcase | 1.60 s / 401.30 MiB | 1.64 s / 405.08 MiB |
| Motorcycle and SUV rider regression | 1.24 s / 363.36 MiB | 1.26 s / 385.75 MiB |

Rider memory varied between runs. The showcase ran without rendering, and the rider benchmark uses its standard exterior-camera route. Neither measures cockpit GPU cost. The graphical Mobile and Compatibility launches aborted before drawing a frame. Rendered appearance, remaining clipping and Android hardware behavior need hands-on review. No in-game screenshots were captured.

The signed Android evaluation build is **0.9.3** with version code 17. It uses the 0.9.2 application ID and certificate. APK signature and 16 KiB alignment checks passed.

## Mac launch and manual review

```sh
godot_bin="$HOME/Documents/Codex/2026-12-14/set-up-my-existing-echocity-folder/tools/Godot-4.7/Godot.app/Contents/MacOS/Godot"
project="$HOME/Desktop/ECHOCITY-GODOT-PROTOTYPE"
"$godot_bin" --path "$project" -- --vehicle-practice
```

1. Board the Bastion with **E**. Press **V** twice. Look ahead, then look gently left and right. Check road, hands, wheel and cluster visibility while steering, accelerating, braking and reversing. Switch through Chase and Close to check the full seated driver through the side glass, then dismount.
2. Launch the same command with `-- --enemy-practice`. Press **T** for Sentinel, Watcher, Mixed Patrol, and Guardian. Check the charge tell, flight motion, core colors, and response to weapons and Pulse.
3. Launch without trailing arguments for the menu. Check **Armory → Suit Customization**, **Level Selection**, the mission dispatch and results, then use **Free Roam** to compare the Relay streets and Ashwood on Low, Balanced, and High.

Raven and the robots retain their source proportions and skeletons. This pass tunes their surfaces, pose timing and feedback. Film-quality asset replacements, animated doors, and a full visual clipping audit remain open.
