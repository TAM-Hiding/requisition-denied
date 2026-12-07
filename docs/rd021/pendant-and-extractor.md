# Pendant storage and extractor contact

The OC-01 pendant measures 125 × 85 × 242 mm. RD-020A rejected it from an empty 400 × 260 × 170 mm deep utility pouch even though the packing solver could fit it. The same revision offered the detached pouch as an active tool and let the ordinary quick-equip command draw it.

## Operating the pendant

1. Wear the service belt. Pick up the deep utility pouch from the personnel bench, mount it in two free belt cells and assign it a number key. The two front cells of a newly acquired belt are free.
2. Pick up the physical pendant. With the assigned pouch empty, press its number key to stow it. The deep pouch's spring clip gives the pendant priority when other items share the pouch. The smaller pouches still enforce their openings, and the shaped wrench and thigh holsters still enforce their tool types.
3. Press the same number to draw the pendant. Inside the Engineering Test Hall, press **V** to connect and operate the crane. **V** disconnects while keeping the remote in hand. The pouch key returns it directly to that pocket and disconnects a live link. The crane brakes from its current velocity.
4. To carry a detached loaded pouch or toolbox, use **Pick up** in the world or **Carry in hand** from the satchel. **Equip** and the active-tool hotkeys select hand tools and the pendant. Ordinary cargo, boxes and wearable modules can be held, searched and returned through their physical ownership paths.

![OC-01 pendant clipped to a front-mounted deep utility pouch](visuals/pendant-clip.webp)

Three separate Godot processes save a connected, held pendant, resume and stow it with its assigned key while the trolley is moving, then resume and draw it again. The tests check the original instance registration, crane pairing, binding and hand-return pocket, zero motor demand after stow, and the absence of a restored live input session. They also reload commanded-on and commanded-off fan states. Run `godot --headless --fixed-fps 60 --path . --script tests/validate_pendant_storage.gd`.

## Extractor EX-2

Four close-range rays through the RD-020A extractor passed through its visible hardware. The new housing uses an octagonal shroud, a rear throat, a hub and four fixed braces. The seven stopped blade colliders share the rendered blade mesh and its authored pose. At operating speed, a shallow circular contact region replaces the individual blade colliders. Existing collision layers let Aurora's clearance queries see the fixed housing.

The contact region displaces each entering body once. A brief exit cannot reset the half-second contact cooldown. Tangential and outward response depend on actual rotor speed. Rigid-body impulse is capped at 13 N·s and Otis's added speed at 4.4 m/s. Aurora receives an off-centre impulse and uses her existing attitude controller to recover.

| Actual contact in the Facility | Measured response |
| --- | --- |
| Loose wrench, running | 3.08 m/s peak outward speed |
| Loose wrench, coasting | 0.89 m/s peak outward speed |
| Aurora, running | 3.15 m/s peak outward speed and 9.15 rad/s transient spin |
| Otis, running | 3.95 m/s peak outward speed |

![Aurora entering the rotor region, deflecting and moving back into the hall](visuals/extractor-contact.webp)

The fixed-step acceptance test also checks Otis's capsule against the shroud, physical obstruction by a stopped paddle, resting silence from the impulse system, and recovery after coast-down. Run `godot --headless --fixed-fps 60 --path . --script tests/validate_extractor_contact.gd`.
