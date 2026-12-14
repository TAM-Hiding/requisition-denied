# Inspection rigs and RC-8 deck

Use the OEM prototype list in the Engineering Test Hall. Leave the industrial delivery pad clear. Each order uses the same recipes as loose delivery. The fixture locates the articles, probes each mating pair and installs ordinary Grade 8 Uni-Bolts. No jig node, special machine definition or controller survives delivery. Remove one corner bolt to detach a limb. Single-bolt joints make these inspection rigs easy to dismantle. Reinforce them before subjecting them to heavy loads.

| Order | Construction | What to inspect |
| --- | --- | --- |
| Scrap plate | 750 × 430 × 18 mm flat stock, three MA-2 arms, VC-1 and BP-I | Cycle two arms simultaneously. Each draws 180 W while moving. Requesting a third during the stroke exceeds the 400 W pack limit. Try it again once a joint stops. |
| Wheeled camera frame | Same stock, wheel centres at X ±245 mm and Z ±190 mm, alternating MW-I hands, VC-1 and BP-I | Inspect ground locomotion capability and compare the forward stalk with the rear-facing stub. The scout has no seat or head. |
| Heavy digitigrade chassis | RF-III with two LD-3 legs at 360 mm hip pitch | Inspect the offset knees and foot clearance. This passive stance specimen weighs 209 kg. No cluster, pack or gait controller is installed. |
| Radial crab | RC-8, 4/6/8 LR-1 legs, two keyed sockets, VC-1, BP-I and OC-3 stalk | Release the pack or controller, lift it clear, then reseat it. The machine loses powered poses on release. Leg motion is a pose exercise. The rigid support proxies stay at the parked soles. |

## Radial interface

The Ø820 × 24 mm sandwich deck weighs 12.4 kg. Its origin is the centre of the underside. For N legs place the 100 mm square mounting faces on a 285 mm radius at angles (i + ½) × 360° / N about +Y from +Z. Point local +Y down and local +Z outward. A free corner is 39 mm off-centre on both flange axes. The closest adjacent centres on the eight-leg deck are 218 mm apart, exceeding the 141.4 mm flange diagonal. Soles rest 320 mm below the deck on a 655 mm radius.

Place socket centres on the top face at X −172 mm for BP-I and +193 mm for VC-1. Seat the removable parts along socket +Y. Bolt the forward-facing stalk at Z −262 mm. The centre square accepts flat-stock welds. The curved rim uses convex sectors for contact. The rear sector remains available for custom fittings.

## Optional Stage I adhesion shoe study

The proposed LR-1 shoe replaces the parked sole within its 2.8 kg limb allowance. A compliant 80 mm suction cup would need roughly 32 kPa differential pressure for 160 N normal holding force. The 12 W per sealed shoe allowance assumes low leakage and an isolation valve. Seal quality, pressure, friction, peel moments and thermal performance require future validation. Porous or unpressurized environments may preclude suction.

The read-only `OemPlatform.pad_study` screens parked rigid assemblies. It weighs the physical root, excludes broken or posed legs, probes static floor contact within 2 mm of the sole and budgets spare output after control and active OEM loads. At least three qualifying contacts and 1.4 times the assembly weight are required. The study assumes no competing propulsion or loose cargo. It neither applies force nor consumes charge. RD-030B will need continuous contact, power allocation and load distribution before any traversal test.

| Legs | Assembled kg | Weight N | Proposed normal capacity N | Proposed hold W including controller and stalk |
| --- | ---: | ---: | ---: | ---: |
| 4 | 41.93 | 411.3 | 640 | 56 |
| 6 | 47.53 | 466.3 | 960 | 80 |
| 8 | 53.13 | 521.2 | 1280 | 104 |

The figures include the 8 kg, 180 Wh, 400 W BP-I. Eight 32 W actuators plus the proposed hold budget would draw 360 W at full simultaneous rating. Moving shoes lose contact credit. On the four-leg version one lost shoe leaves only 480 N, below the 576 N design threshold.

Run `godot48 --headless --fixed-fps 60 --script tests/fixtures/rd030a/platform.gd` after project import. This checks all six deliveries, physical settling, power, component removal, arm overload, opposing optics and contact sizing. Floor tests do not establish wall or ceiling capability.
