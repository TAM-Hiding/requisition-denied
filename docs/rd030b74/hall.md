# Engineering Test Hall · motion stations and trace

## Playtest

Start in a clear hall. Press **Ctrl+F10** before entering the space under the mezzanine. Walk under the deck to the back, then face the entrance. Use the amber marks. Signs describe success by observation. They have no triggers, constraints or inventory effects.

| Station | Action | Look for |
| --- | --- | --- |
| 01 · Bench | Stop at the line, look down about 45°, wait a second with a free hand, draw and stow a tool. | The palm rests against the edge, then leaves as the hand moves to the real holster. |
| 02 · Wall | Face the stripe, level your gaze and pause. Step away. | The palm touches the wall and releases without moving Otis. |
| 03 · Low duct | Stand on the line facing the entrance. Tap Alt to crouch, hold Alt to crawl, then press W. Try standing beneath the beam and again after clearing it. | The 1.02 m opening admits a crawl and rejects standing beneath it. |
| 04 · Seam | Cross the painted ends of the expansion joint, turn in the open area towards the entrance and stop. | Feet settle. Use F11 during pilot exit to inspect the sole corners. |

Hall-local coordinates use Y up and face −Z. The near bench edge is at (−4, 1.05, 21.55), the wall at X −2 and Z 21.55. Stand at Z 21.94 for either contact. Start the crawl on X 0 at Z 21.53. The roof runs from Z 19.95 to 18.45. The hall’s existing visual seam crosses Z 18.288 over the same continuous slab. The separate [floor investigation](floor.md) tests physical surfaces.

Leave the stations and remove loose articles before resetting with **Ctrl+F10** or stowing with **Ctrl+Shift+F10**. Deployment checks both occupied volumes. It will refuse an obstruction. Keep the stations clear before saving. They are temporary test geometry, excluded from fixed bolt anchors and absent after reloading. They never clear a player build. Plain F10 remains available in the older grip fixture.

## Capture an intermittent fault

1. Press **F11** before reproducing the issue. It starts a fresh rolling window and a read-only overlay. Pilot a machine to select it. Leave F11 active through pilot exit to keep tracking the parked controller. The next pilot session selects its own controller.
2. Once the problem appears, immediately press **F12**. Alternatively pause with F11 and export the frozen buffer with F12. Turning F11 back on clears the previous window.
3. Wait for the saved filename. The exporter writes a local JSON file in `user://motion-<unix-seconds>-<session-microseconds>.json` and prints its absolute path. On a standard Linux install check `${XDG_DATA_HOME:-$HOME/.local/share}/godot/app_userdata/Requisition Denied/`. No upload runs. Preserve the matching screenshot, camera position and build revision.

## Reading the overlay and file

Gold marks the assembly mass centre. Mint outlines the convex hull of current upward external contacts projected onto their mean height. The gait planner can consider future landing positions outside it. Blue marks hand targets and unmeasured corners. The limits read **minimum ‹measured› maximum** in degrees for the main hinge chain. The arm owner is the selected request. Leg labels distinguish manual motion, gait, parked balance and passive mechanics. The steering row shows heading error, Follow thresholds and rejected requests. Palm feedback reports acceptance or rejection.

Red corners exceed 3 mm of **physical collision depth**. A 100 ms flag means six consecutive ticks above that depth on the same leg. Positive depth means below the ray-hit plane along its normal. Negative means above. Rubber compression is listed separately. A red dot alone cannot establish visible clipping. Inspect the actual tread and any attached steel. The probes sample four downward-facing corners per active box including compound shoes. The rays start 80 mm above each corner and end 300 mm below, excluding the machine. Steep faces, deep penetrations and gaps can leave a null depth. The budget is 48 rays per tick. The partial flag marks truncated measurements. Non-box contact still contributes to the contact manifold.

The last 360 ticks cover six seconds at 60 Hz. The JSON contains numeric vectors in metres and transforms as four XYZ vectors for basis X, Y, Z and origin. Each tick records Otis, hand requests, posture and movement. The selected build adds part IDs and recipes, mass, root transform, velocities, steering, power, support, motor targets, contact normals and projected hull. Transition text changes with state. Process frames add camera and interpolated link poses to the latest tick. When render frames outnumber physics ticks only the last presentation sample survives. A missing presentation field means no corresponding frame was sampled. No pixels are recorded.

## Verification

Run `tests/fixtures/rd030b74/hall.gd` headless at fixed 60 fps with isolated user data. The test checks opt-in installation, occupancy refusal, reset, removal, pilot tracking, post-exit monitoring, pause, export and numeric JSON decoding. Set `MOTION_SOAK=1` for a full rolling window and sampler timings. The exporter queues a snapshot to a background writer. Completion can trail the keypress. Native label readability and actual clipped frames require operator review.

A local fixed-60 headless Hall N run passed 26 checks with the longer window enabled. At rest the two physical corner depths measured 5.876 and 4.919 mm while the rubber compressed 5.875 and 4.925 mm. The 360 recorded physics callback samples for the observer had a median of 0.628 ms and a 95th percentile of 4.332 ms. These are elapsed times on a shared worker, including scheduling delays. They exclude rendering, game simulation and file writing. The F12 request returned in 0.53 ms. The recorder does no sampling before F11 or while paused.
