# Step 4 — Raven and skeletal animation

Raven uses an original 17-joint, skinned glTF 2.0 binary with 6,008 triangles
including both selectable helmet crowns. The sculpt uses tapered chest and shoulder
plates, flexible suit sections at the joints, an inset curved visor, armored gloves
and boots, and a powered backpack. Materials use color factors, a directional
metal highlight, and emissive surfaces. Low uses the existing simpler lighting path.
The model has no external texture images.

The renderer deforms indexed vertices at a quality-dependent cadence and reuses
its mesh storage. Transform smoothing and fixed-step movement run independently
of skinning. Hidden first-person poses advance without deforming the mesh, and
the same wardrobe model is skinned as a preview. Low caps skinning at 22 updates
per second, Medium at 30 and High at 45. Distant instances can use 12 updates per
second. Animation is in-place, with gait phase taken from actual travelled distance.
Heel and foot motion are baked, with no inverse kinematics for exact foot planting.

## Animations and controls

- Idle, forward and backward walking, left and right strafing, running and sprinting.
- Jump, landing, crouch, crouch walking and turning.
- Door reach, item collection, Echo activation, damage, defeat and recovery.

Missions, cameras, collision, touch handling and enemy decisions use the existing
gameplay systems. Taking damage can turn the visor red. Echo activation brightens
emissive material. Lethal enemy damage has a short collapse before the existing
checkpoint recovery. Falls outside the world still recover at the checkpoint.

On macOS, press **F3** to open the wardrobe from gameplay. **1–3** cycle armor,
emissive color and helmet. **Left / Right** rotate the preview. **F3** or
**Escape** returns to play. On Android, open **Pause → Raven Kit**, then use its
style and rotation buttons. Settings are stored separately from campaign progress.
Each choice is cosmetic.

## Asset record

| Asset | Source and creator | License and modifications |
| --- | --- | --- |
| Raven GLB | Original ECHO CITY asset from [author_raven.py](../tools/author_raven.py) | Project MIT. Commercial redistribution is allowed with the MIT notice. No commercial-game character, external model, texture pack or motion capture was used. |
| Robot upgrades | ECHO CITY's existing meshes and new scanner housings, fins and cooling components in the game source | Project MIT. The geometry and animated components are original. |
| cgltf | Johannes Kuhlmann and contributors, bundled in the pinned raylib source | MIT. The full copyright and permission notice ship with Android. See [third-party notices](../THIRD_PARTY.md). |

Regenerate the GLB from the repository root using `python3 tools/author_raven.py`.
In Blender, use **File → Import → glTF 2.0**, choose
`games/echocity/assets/characters/raven.glb`, then select the armature and an
action in the Dope Sheet's Action Editor. The runtime accepts a single skin
and indexed mesh, parent-ordered joints, inverse bind matrices, and linear
or stepped translation, rotation, and scale tracks. Blender exports should use
Y-up, group the skinned surfaces into one mesh, and bake cubic curves to linear
keys. The bundled asset has rigid armor pieces and weighted suit joints.

## Build and review

```sh
cd /Users/namangoyal/Desktop/ECHOCITY
cmake --preset release
cmake --build --preset release --parallel 4
./build/release/games/echocity/EchoCity
```

Use **V** to switch between first and third person. Walk, strafe and crouch near
Meridian Gate, use the dispatch and a door, then use Echo Vision. The Rainline
Sentinel offers a route to check damage and recovery. Open the wardrobe, change all
three options, rotate Raven, and relaunch to verify persistence.

Android 0.4.0 retains `com.namangoyal.echocity` with version code 6. The debug APK
is `android/app/build/outputs/apk/debug/app-debug.apk`. The [Step 2E report](ECHO_CITY_STEP_2E.md) remains the record for unresolved device-specific issues.

## Verification and measured cost

The native macOS Release build passed 31 headless regression tests and the separate
physics benchmark. The ASan/UBSan build passed all 10 focused 3D tests. The embedded
GLB loads through the game path in a headless character smoke test. The character
tests exercise skinning, directional state selection, gesture blending, save round
tripping, and releasing and recreating the actor.

Five paired runs on the same Mac used 24,000 fixed ticks per binary after one warm-up.
Times are median process CPU time.

| Headless workload | Step 3F | Step 4 |
| --- | ---: | ---: |
| Simulation only | 0.0724 s | 0.0692 s |
| Simulation, camera and character poses | 0.0894 s | 0.5691 s |
| Pose workload peak RSS | 8.39 MiB | 10.58 MiB |

The extra pose workload averaged about 20 microseconds per fixed tick across this
route. The headless benchmark does not render GPU frames. The desktop graphical
smoke and two GPU-labeled CTests timed out during macOS window initialization.
Blender's macOS startup failed during GPU initialization here. The separate model
preview was rendered from the authored mesh and materials with a CPU rasterizer.
It is a reference render of the asset. ADB listed no phone, so updated in-game FPS,
physical Android behavior, and audible playback are open.
