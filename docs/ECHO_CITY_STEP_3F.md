# Step 3F — Blackout Relay and visual refinement

The city boundary and eight district footprints remain fixed. The district junctions
now use readable signs and contrasting silhouettes such as terrace trees, Aster and
NEXUS gateways, market stalls, and industrial service kiosks. Facility entrances
have wider thresholds, canopy lighting, roof trim, and revised furnishings. Procedural
road textures distinguish aggregate, cracks, paving joints, and bevels. Wet streets
use small, soft neon reflection decals on Medium and High. Contact shadows and decals
share the existing transparent pass, and the existing Low settings skip that pass.

The night sky uses layered horizon colors and a cached star field. A smooth exposure
response and distinct indoor and outdoor key lights help preserve visibility at doors and
stairs. Raven has a tapered helmet, a narrower visor, refined shoulder, glove and boot
silhouettes, and an independent pose input ready for the later character renderer.
Sentinels and Watchers use different optics, sweep their sensors during patrol, and change
to a red alert tint in pursuit. The route guard uses the existing AI and stealth rules.

The score and pursuit layer add a synchronized synthesized pulse and pluck. Metro
footsteps gain a quiet spatial return, and intermittent ventilation and machinery use
the existing positional mixer and indoor crossfade. All new textures, geometry and
sounds are procedural and original to the project.

## Play Blackout Relay

1. From the Meridian Gate checkpoint, head west to the **EVAC DISPATCH** sign and
   interact. You can also track **Blackout Relay** from the mission journal.
2. Follow the amber surface markings toward the Rainline stairs. Descend and use the
   backup breaker at the concourse.
3. Follow the lit conduit east through the existing partition door. Use Echo Vision
   around the far wall, then use the hatch once the scan decodes it.
4. Use cover to pass the Sentinel. Recover the rescue recorder and read the optional
   incident log in the service room.
5. Take the escape stairs and interact with the Rainline Egress checkpoint to upload
   the recorder. This awards one energy cell and leaves the shortcut mapped.

The route aims at a 10–15 minute first exploration with optional reading and stealth.
Its playtime target still needs a timed human playthrough. It shares the campaign
save and inventory with the original missions. The journal tracks one of four missions
at a time, and both maps use the same active goal. On macOS, **L** opens the journal
and **Up / Down** selects a mission. On Android, open **Pause → Mission Log**. The
play-screen buttons keep their original positions and appearance.

## Build and launch

```sh
cd /Users/namangoyal/Desktop/ECHOCITY
cmake --preset release
cmake --build --preset release --parallel 4
./build/release/games/echocity/EchoCity
```

Android 0.3.1 uses app ID `com.namangoyal.echocity` and version code 5. The debug
APK is `android/app/build/outputs/apk/debug/app-debug.apk`. Update with `adb install -r`.
If the installed signing certificate differs, keep the app and its private saves.
The original OPPO reports and combined device test remain in the [Step 2E report](ECHO_CITY_STEP_2E.md) and [Step 3 guide](ECHO_CITY_STEP_3.md#launch-and-combined-android-check).

## Verification and performance method

The 3,904-position district sweep observed the same peak of three streamed
districts and one streamed interior. The peak streamed mesh-entity count increased
from 419 to 474, reflecting the added street detail. These are headless scene
counts and exclude the GPU-only decals and draw calls. To reproduce the sweep,
build the `echocity_pursuit_bench` target and run it with `--districts`.

The headless CPU comparison replays the same 1.2 million fixed-step ticks with
both binaries, with and without `--include-pose`. The reported 125 FPS from the
previous build remains a user observation. Updated frame rate and audible playback
need a graphical playthrough. On the automation host, GLFW timed out before a
window appeared, and the two desktop GPU-labeled CTests timed out in the same
startup path. ADB listed no OPPO during verification.
