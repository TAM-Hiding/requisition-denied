# Material delivery and clearances

Single ordinary structural articles still arrive at the rack. Individual industrial pieces, vehicle modules and all bulk deliveries use the marked hall strip. The strip spans 9.60 × 1.40 m. An unobstructed reference cart still arrives in its original orientation, centered at hall-local (0, 0, 9.5 m). The original four industrial recipes remain individually available, including the 9.144 m beam and 5 t casting.

The rack tests the center, then nearby positions out to each boundary. Loose workpieces can use a quarter turn, modest angled orientations or a displaced center. The first small single-piece delivery retains the original rack release height. Each loose article has its own floor footprint and drops a short distance to settle. The complete skid and reference jig require clearance across their whole envelope. The empty skid and its loose contents remain independently movable.

The planner checks the actual stock collision profiles through the release path. For wheel, seat, battery and controller assemblies, it reserves the envelope calculated from the module's physical colliders. A closed storage cabinet, physical case or assembled vehicle reserves its enclosed volume. A crane-borne rigid load reserves the slab directly below it. Otis, Aurora, static geometry and previous lots participate in collision queries. The enclosure scan stops after four pages of 64 shape hits. A saturated scan returns **DELIVERY AREA TOO CONGESTED** and creates no objects.

A request either reserves all its locations or returns an error before allocating stock serials. The player can request between one and twelve pieces. Heavy industrial stock is single-delivery. A published order locks dispensing through the current physics frame. Accepted quantities include an individual persistent identity for every workpiece and the skid. The planner checks the save format's object-count and serial limits before committing.

## Bounded regression

Run `godot --headless --fixed-fps 60 --script tests/validate_material_delivery.gd`. On the shared Linux runner, one 83-check pass gave the following elapsed times. Successful times include body construction and scene insertion. Query counts also include the initial enclosure scan. Successive lots below shared the same pad.

| Request | Outcome | Physics queries | Elapsed |
| --- | --- | ---: | ---: |
| Twelve large plates with one remaining plate slot | Complete order rejected | 38 | 0.94 ms |
| Twelve round tubes on a fully obstructed pad | Complete order rejected | 1 | 0.71 ms |
| Twelve angle sections | Delivered | 13 | 0.81 ms |
| Twelve long square tubes | Delivered alongside angles | 280 | 3.18 ms |
| Four Stage I wheels | Delivered alongside both lots | 153 | 9.51 ms |
| Two Stage I batteries | Delivered alongside all earlier lots | 99 | 4.28 ms |

The same test places a real cabinet around the nominal release point, brings Aurora onto the pad and builds the reference cart there. A separately attached crane sling suspends the existing industrial beam over the centerline. In each case, the scheduler finds clear exterior floor. A 260-body clutter fixture verifies safe refusal on scan saturation. The sampled positions constitute a bounded search. An unusually tight or irregular free region between samples can still require moving some stock.
