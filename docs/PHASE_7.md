# ECHO CITY · Phase 7 · Combat and enemy behavior

## Confirmed defects

- Enemy Practice created Sentinel and Watcher with the same harmless damage binding as the weapons range. The AI reached its attack state and emitted a strike, but no integrity damage was connected. In the same 220-frame reproduction, Sentinel landed one attack and Raven stayed at **100** before the fix. Raven dropped to **83** after the fix.
- The Relay Watcher was positioned outside with a patrol leash that ended ahead of the front door. The shared sight eligibility check rejected Raven inside the Exchange before running the line-of-sight ray. The Relay encounter now includes the interior corridor. A live scene test opens the real shutter and confirms a connecting attack on Raven inside.
- Ranged robot strikes previously called fixed damage directly. Now the windup locks a target point and releases a physical flight segment. Solid scenery blocks the impact, and Raven can move out of the shot or use Shield or Dodge. The mounted target uses the actual vehicle collision body. Pulse cancels an unspent windup. The Awakening remains a movement tutorial and the ordinary weapons range remains a harmless target range.

## Combat changes

Sentinel navigates and uses a close strike or a visible ranged windup according to distance. Watcher uses a swept probe when hovering around obstacles, with a branch around a blocked route and a tracked firing line. Both keep the existing perception, investigation, alert, search, recovery and patrol states. A short last-seen window prevents single occluded samples from immediately resetting pursuit. Firing draws nearby units' attention. Robots use charge, attack, hit and available shutdown animations from their existing licensed rigs. Hit flashes, a compact impact effect, synthesized fire, hit and shutdown cues, health bars and directional damage text report actual combat events. The three player weapons keep their original damage, capacity and unlock rules. Confirmed hits and armor deflections produce separate feedback.

Guardian practice and Level 10 use the same boss controller, with three warning patterns, Pulse exposure, a live phase and health bar, a synthesized combat track, a shutdown cue and a defeat banner. Cover blocks the sweep. The rupture fields remain area attacks. Chapter rewards continue to come from the mission. A first defeat of a streamed patrol in Free Roam grants **20 XP and one salvage** in the roaming save. Existing spawn exclusion radii and campaign save isolation apply.

Easy, Normal and Hard change detection buildup, alert delay, windup duration, cooldown, integrity and damage. **Main Menu → Settings → Combat difficulty** saves the story-profile preference. The pause menu can change the current difficulty. Enemy Practice applies that change only to the practice session. Free Roam has its own autosave.

Enemy projectiles are limited to 16 in flight. Their visible effects are pooled. Swept queries run only on active projectiles, and distant streamed robots stop stepping and updating animation. The existing graphics presets and streamed-world chunk budget are unchanged.

## Try the combat arena

Open **Practice Mode → Robot Encounters**, or launch directly.

```sh
"$HOME/Documents/Codex/2026-12-14/set-up-my-existing-echocity-folder/tools/Godot-4.7/Godot.app/Contents/MacOS/Godot" \
  --path "$HOME/Desktop/ECHOCITY-GODOT-PROTOTYPE" -- --enemy-practice
```

- **T** cycles Sentinel, Watcher, Mixed Patrol and Guardian. Each encounter restarts with a full loadout and integrity.
- **F2 → Next Encounter** or **Reset Arena** works with mouse or touch. Set combat difficulty in the same panel and select Resume. **E** at the safehouse rack also resets the range.
- **1–3** equip, **right mouse** aims, **left mouse** fires, and **R** reloads. **Q** is Suit Pulse, **G** is Shield, **V** is Dodge, and **X** is Echo Vision. Android shows the corresponding touch actions.
- Advance from the safehouse toward the Exchange to draw fire. Break the marked line with cover. Against the Guardian, move out of the marked attack, approach within Pulse range, then shoot the cyan core.

## Scope

Robot models and skeletons remain the commercially usable Quaternius assets credited in the [asset notices](../assets/Prototype-LICENSE.txt). The Phase 5 Hunter remains a fast story variant. A separate Stalker and heavy Hunter were deferred. District combat uses the existing security posts, patrols, reserve sites and vehicle pursuit mission. Visual effects and the boss audio mix still need a graphical playtest.

## Verification

Godot 4.7 imported the project. All 20 local headless scenarios passed, including the live-combat test, all ten missions, both Escape Protocol vehicles, world streaming and collision, save isolation, equipment, and the art baseline. The combat test uses the actual player capsule and the normal damage handler for ranged, melee, shield and dodge outcomes. It also checks each weapon's damage, shutter combat, difficulty persistence, the Guardian practice core, and a naturally streamed Floodline patrol with a one-time reward.

The median results from three 1,800-tick fixed-step headless runs were **1.48 CPU seconds and 394.45 MiB peak RSS** at Phase 6, and **1.56 CPU seconds and 397.86 MiB** during Phase 7. These measure the simulation and process memory. Both macOS renderer attempts aborted before drawing a frame. No rendered FPS, audio mix or physical Android gameplay was measured.

The signed arm64 Android evaluation APK is **0.9.0**, version code **14**. It uses package ID `com.namangoyal.echocity.evaluation.phase3i`, with the 0.8.0 signing certificate. APK signature and 16 KiB alignment checks passed.
