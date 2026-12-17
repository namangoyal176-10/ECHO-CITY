# Relay Exchange · Phase 2B · 0.3.1

Relay Exchange is a bounded district. Sealed security gates, façade backs and road debris mark the street and alley limits, with distant scenery beyond. The district portal registry identifies future Commercial, Residential, Hospital, Industrial, Research, NEXUS HQ and Metro connections. The uplink is the local safehouse and checkpoint. The front and rear Relay Exchange shutters still open automatically. A world-envelope check recovers any player who escapes the physical perimeter or falls underneath the district floor.

Take the rear access ramp to the roof and read the night shift dispatch. It releases the maintenance gate in the service alley. The cache there replenishes actual reserves and pulse cells. These discoveries and the checkpoint are saved alongside the original mission milestones. Several district entrances are scenery and signposted as sealed.

## Weapon acquisition and display

Phase 2 unlocked the armory only after a brief interaction next to the dispatch terminal. There was no visible object to collect. Once equipped, the imported mesh was centered on the wrist and inherited the wrist's orientation. The rig probe resolved the actual right-hand bone and showed model bounds extending back across Raven's body. The issue rack now shows ECHO-X1, supplies a contextual prompt, plays a pickup pose, equips the rifle, and issues all three slots. Existing saves past the issue milestone retain their weapons.

The mount follows the existing right-hand attachment, with a normalized basis, individual model/grip offsets, and separate muzzle anchors. Slot changes update the visible mesh, while aiming blends Raven's left arm toward its support grip through Godot's TwoBoneIK3D. Reloading releases that brace and uses a weapon-specific duration and cant. ECHO-X1 uses its own original long, cyan-lit mesh. INFERNO and THUNDER use different existing licensed GLBs. See [asset notices](../assets/Prototype-LICENSE.txt).

The safehouse previews the three loadouts. Interact there to display cell capacity, range and damage and to resupply. Developer practice mode starts with all slots issued and a moving Sentinel target. Interact at the bench to refill and reset the defeated target. The mode does not load or write the campaign save. See the [launch and controls](../README.md).

## Verification

| Route | Local headless result |
| --- | --- |
| Dead Channel | Passed in 707 ticks, including both shutters, original pulse reward and save round trip |
| Operation Blackout | Passed in 649 Blackout ticks. Rack acquisition and auto-equip, three weapons, four confirmed hits, one reload and rear extraction |
| District | Passed in 693 ticks. Six perimeter collision probes, one forced out-of-bounds recovery, a traversed ramp, rooftop dispatch, cleared supply gate and saved discoveries |
| Practice | Passed. Three distinct mounted models, only the active model visible, three camera-aimed projectile hits, one reload and isolated progress |

Four alternating runs per version used the same 1,800-tick Dead Channel benchmark on this arm64 Mac under Godot 4.7. Median CPU time was **1.266 s** in Phase 2 and **1.298 s** in Phase 2B. Median peak resident memory was **323.0 MiB** and **335.9 MiB**, respectively. These are headless simulation and resource-loading measurements. GPU timing and playable frame rate still need a graphical run.

The 0.3.1 arm64 debug APK retains the evaluation application ID and passes signature and ZIP alignment checks. Android hardware and touch play remain untested. The Mobile and Compatibility graphical launch attempts aborted in the automation session before capture. Frustum and attachment assertions cover runtime transforms, while exact hand grip, clipping in motion, and readability at different window sizes still need visual review.
