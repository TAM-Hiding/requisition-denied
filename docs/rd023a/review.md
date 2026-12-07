# RD-023A independent review

## Escape from an obstructed grip

I compared the submitted placement code with RD-023 at `14909653ba3319660db2f59c338392b247561c58` using a separate headless Facility harness. I grabbed and pinned a left Stage I wheel. I then moved a 0.78 × 0.10 × 0.78 m static crossmember 0.08 m above the wheel origin, rejected a normal placement and sent Escape through the interaction UI. Both runs used the same setup.

| Result | RD-023 | RD-023A |
| --- | --- | --- |
| Normal placement permitted | No | No |
| Active grip / support owner after Escape | Both retained | Both cleared |
| Wheel after Escape | Frozen, layer 1024, mask 0 | Dynamic, layer 1, mask 1 |
| Ordinary save immediately after trial | Refused | Succeeded |

The candidate wheel moved 0.0484 m from the obstructed pose across release and the next ten physics ticks, with a sampled peak speed of 0 m/s after handoff. Gravity was disabled on this wheel to isolate the correction. This tests a staged intersection with a static member. It does not measure impact forces on every custom assembly.

Placement confirmation and cancellation formerly shared the same release-clearance veto. The candidate keeps the veto on confirmation and gives Escape an independent exit. A limited separating move can settle a shallow intersection. In deeper intersections the physical solver can subsequently wake the released body.

## Cold restoration of predecessor worlds

I generated these regression inputs in separate historical checkouts, then ran fresh candidate processes using the ordinary Continue menu. The archived documents are complete real saves, each compressed losslessly and verified before use.

| Writer | Saved world | Uncompressed SHA-256 | Candidate checks |
| --- | --- | --- | ---: |
| RD-022C | Occupied, parked custom carrier continued from the RD-022B fixture, 127 entities and 46 fasteners | `81a4cbe05fc99d5b39888ed0f9ca606f0e652134e471c16c059f5cd7f9240cd7` | 17 |
| RD-023 | Wait assignment, delivered wheel and battery, unseen mechanical noise and a seated Uni-Bolt, 53 entities and one fastener | `909abd3d7a285af1b1cb3ae89da27fd7d9d0249241ae9a7ca4a0c7e6f3ab9777` | 9 |

The historical cognition restore resolved the same wheel entity, reconstructed the fabrication inference, recognized a repeat and started without replaying the old line or inference job. The RD-022C reader restored equipment, cart topology and occupancy along the previously published route. Run `python3 tests/validate_aurora_legacy_saves.py` after importing the Godot project to repeat both trials.

In a separate 10-check trial, I saved world A during a submitted local inference and world B after recording an unrelated mechanical noise in the same user directory. I restored each file into a freshly constructed Facility. Each retained its own observation and both restored with no pending inference, pending synthesis or playing audio. This exercise covered the active-job save boundary independently of model and voice availability.
