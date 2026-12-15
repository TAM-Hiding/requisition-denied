# RD-030B.5 · Starting lift and catalog audit

Start a **new game** to test the revised Otis. Check Inventory for the chassis lift rating and the centered lift available after gear. Aim near the middle of the part. If a BP-III only drags, check for an extra tool or cargo and move the grip inward.

| Otis specification | Nominal actuator | Manufacturing range | Center lift with 3.4 kg starting gear |
|---|---:|---:|---:|
| Previous V2 | 75 kg | 71.25–78.75 kg | 67.85–75.35 kg |
| New V3 | 79.5 kg | 78.5–80.5 kg | 75.1–77.1 kg |

Only the Facility's new Otis gets the V3 lift draw. Other attributes keep their seeded values. Standard chassis generation remains V2. Continue preserves V2 and V3 rolls. Untagged V1 saves retain their existing one-time migration to V2. No article masses changed.

Equipped and stored mass reduce the rating kilogram for kilogram. For a horizontal grip offset of more than 0.35 m from the combined center of mass, divide centered lift by `1 + 0.42 × (offset_m − 0.35)`. A two-handed grip on an articulated group can brace up to 0.10 m toward its center before this calculation. Connected links count toward the lifted mass even when the grab lands on just one link. Floor handling uses the separate 1,450 N force budget scaled by available lift divided by rating. With the minimum V3 and starting gear this gives about 1,387 N and a drag limit of 177 kg. A heavier build still needs a crane or disassembly.

## Reproduction and measurements

Run `godot --headless --fixed-fps 60 -s tests/fixtures/rd030b5/capacity.gd` after importing in Godot 4.8 stable. Seed 1638 gave the weakest first manufacturing draw among seeds 0–4095. Each article was spawned in free space, targeted through the camera ray at the first active shape and grabbed through ordinary precision placement. The test checks suspended mass and release on each successful lift. These are controlled pickup trials, not a count of all possible grip positions or a native build sequence.

| Seed 1638 | Baseline 40f3339 | Candidate |
|---|---:|---:|
| Chassis rating | 71.25210 kg | 78.50056 kg |
| After starting equipment | 67.85210 kg | 75.10056 kg |
| Same gear at 1 m offset | 53.30 kg | 58.99 kg |
| With an additional 3 kg Uni-Bolt, centered | 64.85 kg | 72.10 kg |
| Individual articles lifted with starting gear | 33/37 | 37/37 |

The BP-III, RF-III and both LD-3 variants exceeded the old sample's capacity. All four now lift. With both tools the BP-III still enters supported handling with live physics. The candidate also checks V3 capture and decoding at and just beyond both rating limits.

## Rated mass by requisition entry

Each left and right pair counts as two articles. Values are kilograms per article, including articulated links. Numbered series are listed in ascending tier order.

| Vehicle entries (13) | Mass |
|---|---:|
| Cluster / seat / eye / caster | 5.5 / 11 / 1.4 / 3.5 |
| Batteries I–III | 8 / 24 / 74 |
| Wheels I–III, each hand | 6.4 / 14 / 33 |

| OEM entries (24) | Mass |
|---|---:|
| Frames I–III | 11 / 32 / 71 |
| Adapters 1–2 / 2–3 | 1.8 / 4.6 |
| VC socket | 1.6 |
| BP sockets I–III | 2 / 3.4 / 5.4 |
| Arms II–III, each hand | 17 / 43 |
| Legs II–III, each hand | 20 / 69 |
| Radial leg / stub / stalk | 2.8 / 0.72 / 1.23 |
| Heads I–III | 3.5 / 9 / 21 |
| Deck | 12.4 |
