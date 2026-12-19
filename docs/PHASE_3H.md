# ECHO CITY · Phase 3H · 0.5.1

## Driving

Find the Meridian Motor Pool beyond Meridian Market's north gate. The **Kestrel motorcycle** and **Bastion armored SUV** have separate dimensions, steering, acceleration, reverse limits, camera offsets and energy use. The same controller can accept another vehicle profile. The detailed source models are the Mint Cyberpunk Motorcycle and Armored Black SUV, both published under CC0. See [asset notices](../assets/Prototype-LICENSE.txt) for provenance.

Press **E** beside a vehicle to enter. Use **W** to accelerate, **S** to brake and reverse, **A/D** to steer, and **Space** for the handbrake. The mouse orbits the collision-aware camera. It pulls back with speed and recenters after a delay. The settings sensitivity applies to driving. To exit, slow down and press **E**. The controller checks clearance, ground slope, and a standing capsule on either side and behind the vehicle. If none is clear, Raven stays mounted. **R** recovers at a service bay. Mobile presents dedicated driving controls and camera drag. Desktop and Android controls use the same input actions.

The physics is arcade-tuned. A kinematic chassis handles swept collision. Four downward rays sample support and drive visual suspension compression and body roll. The hub accents rotate with wheel travel. The source tire geometry is part of each static imported body. Raven uses a seated pose on the motorcycle and is hidden inside the SUV. Animated hand alignment, tire deformation, and door animations are future polish.

The driving HUD displays speed, condition, energy, and pin distance. Driving suppresses on-foot weapons and Suit Pulse. Vehicle noise feeds the existing enemy detection system, the chassis can take attack damage, and a vehicle-only robot collision layer protects robot bodies without changing pedestrian movement. Motor pitch, tire sound, brake, impact, entry and recovery cues use the existing Effects volume.

## World integration and gameplay

The phase retains the 960 × 960 m footprint. A driving regression exposed the raised river deck edge: the bike stopped before the bridge at the 13 mm collision lip. The bridge and approaches now use aligned collision surfaces. Meridian and Lantern's textured road overlays are visual and the underlying terrain supports travel through those intersections. Tests drove through the Meridian-to-expanse seam and both Floodline bridges.

The existing streamer retains its chunk cap. It considers driving speed and a forward projected position when scheduling background work. Road, approach and bridge collision stay resident. Vehicle transforms, condition, charge, discoveries, cargo and livery are written to the existing save namespace. A drive resumes with vehicles parked where saved and Raven at the current campaign spawn or checkpoint. Out-of-bounds recovery parks the vehicle at a service bay.

The two initial vehicles are discoverable in play. Service stations refill energy and repair damage. Park at Bastion Freightworks and collect its relief cargo, then park the same vehicle at the Glassline bay to complete delivery. The one-time reward is two repair parts and cyan livery for the fleet. A repair part can restore a damaged chassis at a service station. Vehicle practice begins near both vehicles and never loads or writes campaign progression.

## Verification

- The vehicle regressions verify entry, camera handoff, acceleration, steering, braking, reverse, collision damage, a blocked dismount, a clear dismount, recovery, both speed limits, live chunk streaming, delivery and the save round trip. A second test selects both vehicles in the isolated practice range.
- The final direct driving scenario crossed the Meridian seam and both bridges. It recorded **104.4 km/h** for the motorcycle and **90.0 km/h** for the SUV, with no floor faults.
- The extended threaded driving run ran **3,588 simulated ticks**, queued **29 forward prefetch requests**, released **74 chunks**, peaked at **10 resident chunks** and recorded **zero floor faults**. On that run vehicle controller peak time was **0.093 ms**, the streaming update peak was **1.668 ms**, and process peak RSS was **287.3 MiB**. It counted **8,512** motorcycle and **5,800** SUV ground rays. Separate cold/contended passes recorded higher spikes, including a streaming update near **31.5 ms**. These values are headless, and do not characterize a rendered frame.
- Four alternating 1,800-tick headless Dead Channel runs measured **1.496 s** and **1.570 s** median CPU time for Phase 3G and 3H respectively. Median peak RSS was **376.9 MiB** and **384.6 MiB**. The shared-route benchmark includes startup and the parked fleet.
- Both graphical launch attempts aborted before a rendered frame. GPU time, drawing cost, actual audio mix, visual fit of the seated pose, playable FPS and Android hardware controls remain unverified.

See the [launch and test commands](../README.md).

The signed arm64 evaluation APK uses version 0.5.1, code 8 and target SDK 36. Signature and 16 KiB alignment checks passed with the existing evaluation app ID and signing certificate. The Android inspection tool reported the same optional themed-icon warning.
