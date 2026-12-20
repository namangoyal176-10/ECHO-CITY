# ECHO CITY · Phase 3I · 0.5.2

## Why Raven floated

Phase 3H used a single sampled walk pose with upper-arm and thigh offsets, scaled Raven vertically to 78%, and then placed the entire character 0.74 m above the chassis origin. In the recorded headless inspection, that put the hip joint **1.611 m above the motorcycle origin**, above the model's **1.24 m** overall height. The imported skeleton uses centimetre-scale coordinates and had no vehicle-space seat, grip or peg targets. The SUV entry routine hid the rider. The actual wheels belonged to welded source meshes, while added spokes spun on independent pivots.

## Rider and vehicle changes

- The seated solver uses the existing Raven skeleton at full scale. The pelvis follows a seat marker on the sprung chassis. Two-bone IK with elbow and knee poles fits both hands and both feet to contact markers. The motorcycle grips and the SUV steering rim carry their markers as they turn. The bike uses an upright head relative to a forward-leaning torso, and the seated SUV rig fits within the driver side envelope.
- Riding transitions cover approach, mounting, seated idle, launch, cruise, high speed, left and right turns, braking, stopping and dismounting. The walk and run animation player yields the skeleton to the mounted pose. It resumes on exit along with the weapon and on-foot controls. The controller prefers the driver side, then checks the opposite side and rear using floor, line and capsule clearance queries.
- The wheel-mesh conversion preserves every source triangle and reuses the original albedo, normal and ORM maps. Independent front steering, wheel spin based on actual travel, four-ray visual suspension and chassis pitch/roll leave the arcade collision body upright. A grounded handbrake now settles residual lateral and forward motion after stopping.
- The chase camera eases yaw, pitch, arm length and FOV with speed. A brief sphere-swept blend hands off to and from the on-foot camera. Headlights use one shadow-free beam on the driven vehicle, with emissive tail lights that brighten under braking. The original vehicles retain PBR surfaces and shadow casting.
- Floodline bridge and service-culvert signs now have support frames and one-sided lettering oriented toward each approach. Base road and bridge collision and the 960 × 960 m world layout are preserved. Floor rays sampled both culvert ramps and the passage floor.
- Both engine loops, tire roll, braking, suspension, collision, latch and recovery play through the existing Effects bus. The SUV motor and suspension clips are original synthesis. The Phase 3H campaign save fields and app ID are retained. Vehicle practice remains isolated.

The derivative meshes, implementation files, and audio generators are described in the [asset notices](../assets/Prototype-LICENSE.txt). The original C++ project is separate.

## Verification and manual review

All **13 headless regression checks passed**. The 12 existing gameplay checks and the new rider regression cover the isolated practice start, seat and limb alignment, front steering and six tire meshes, stopping and reverse, left/right lean, rider state, safe exit, camera handoff, collision, streamed travel, cargo and save round trips. The driving route reaches **104.4 km/h** on the motorcycle and **90.0 km/h** in the SUV, with **zero floor faults**. The Phase 3I rider checks sample joint origins, with a maximum observed error of **0.015 mm** at idle and during turns. Skin-to-mesh clearance requires visual review.

Three alternating 3,588-tick headless drives per version on the same Mac measured median CPU time of **2.126 s → 2.343 s** and median peak process memory of **386.5 MiB → 388.4 MiB** from 3H to 3I. The extended route reached both speed limits and had zero floor faults. These figures include startup and world streaming. Both vehicle controllers retain four support rays per simulation tick.

The arm64 Android export uses version 0.5.2, code 9 and target SDK 36. The available debug signing certificate differs from Phase 3H. The evaluation APK uses a separate Android app ID, `com.namangoyal.echocity.evaluation.phase3i`, so it can coexist with the previous install and starts with independent save data. The project keeps the original app ID for a future build signed with the original key.

Godot 4.7 graphical launches on the current Mac runner aborted before the first frame in Mobile and Compatibility. There are no new in-game screenshots or rendered frame measurements. The source mesh is welded, so the rotating wheel sections are best-effort cuts. Inspect wheel seams, hand contact, and the view into the SUV from the driver side during a graphical review. The SUV uses a procedural seat transition and has no independently animated door. Audio mix, touch controls and physical Android runtime remain to be checked on hardware.

Run Vehicle Practice from Terminal.

```sh
godot_bin="$HOME/Documents/Codex/2026-12-14/set-up-my-existing-echocity-folder/tools/Godot-4.7/Godot.app/Contents/MacOS/Godot"
"$godot_bin" --path "$HOME/Desktop/ECHOCITY-GODOT-PROTOTYPE" -- --vehicle-practice
```

Approach either vehicle and press **E**. Orbit with the mouse to inspect the front, side and rear. Use **W**, **A/D**, **S** and **Space** to see wheel travel, steering, reverse and braking while Raven remains seated. While stopped, press **E** to return to foot. Drive north to Floodline to inspect the approach signs and bridge. See the [full controls](../README.md).
