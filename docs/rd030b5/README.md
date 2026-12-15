# RD-030B.5 · Handling and fabrication

[Run the four Hall trials](fixtures.md) · [Otis and catalog measurements](capacity.md) · [Supported motion and LD-3 trials](supported.md)

Godot 4.8 stable, starting at `40f33397f633b74a3f208d4f34c8a81b729d92ab`. GitHub run 49477273566 passed its retry. The original wheel obstruction reproduced locally on the unchanged checkout.

## What went wrong

1. The code treated every overweight grab as a rotation lock. Its early return skipped B and J as well. Supported grips now keep the real bodies live and feed the same placement input to bounded forces. Empty-handed G still operates PhysicalGrip for traversal. Use Shift+G for precision.
2. Articulated lifts counted the correct mass but measured leverage only on the selected link. The grip now uses the combined mass moment. A 100 mm two-hand bracing allowance lets a 477 mm offset on the resting LD-3 clear the existing standard-chassis test. Both sides rose 334 mm. A swept partner used to truncate the movement before the solver could resolve sliding. A 120 mm diagonal request now travels 120 mm along the plate and stops 20 mm down on contact. Thin barriers still block.
3. A rotating swept envelope could extend into a neighboring face near contact. A blocked packet discarded all subsequent turns. Manual rotation can now retreat along a contact normal by up to 18 mm per gesture, with separate clearance checks for translation and rotation. The plate tilt test reached 1.70° with 9.1 mm of relief. A failed direction consumes only that packet.
4. J previously lacked an interface for several ordinary stock shapes. It now selects exterior flange walls or the actual triangular face centroid. In seven horizontal and vertical approaches the final gap was 0.538–0.542 mm with angular error below 0.001°. B and J remain deliberate. FastenerSeating keeps its 7.5 mm draw-in, 2.5° alignment and swept path checks. No global collision tolerance changed.
5. The suspended cart entered the frozen preview between physics ticks. Pressing toward the deck could never satisfy the old withdrawal-only direction test. The trapped pack then accumulated overlap until even an outward pull exceeded the 25 mm limit. In trial 5 the baseline first overlapped by 1.43 mm and ended 53 mm deep. The wheel named at confirmation was a real late intersection. The pack was already independent.
6. Clearance now builds a local separation from penetrating contact pairs on a moving support. The final direction must satisfy every existing contact and the full motion cast, including Otis. The end must pass ordinary release checks. An awake stationary beam does not qualify. Deep embedding and a second obstruction remain blocking. Escape does not require a valid placement.
7. A detached cartridge can have a bolted foot while its own fastening reference is empty. Grips now watch the facility graph and compare membership and solver identities on revision changes. Removed links and changed groups cancel. The existing disassembly path restores solver collision, velocity and joint exclusions. RD-030B.3 removal and lift tests cover powered and unpowered machines, flanges, and suspended foot stock.

## Reproduction

Run `GODOT_BIN=godot bash tests/validate.sh` with Godot 4.8. The last six scripts cover capacity, mating and rotation, phased withdrawal, supported handling, Hall delivery and LD-3 fabrication. For a timing sweep use the following after import.

```bash
for trial in {1..24}; do
  TRIAL=$trial godot --headless --fixed-fps 60 -s tests/fixtures/rd030b5/withdraw.gd || break
done
```

Each trial keeps the original checks and varies the chassis seed and settling delay by three ticks per seed. Compare the original 28 assertions when running against the baseline. The candidate also checks travel beyond the wheels and independent collision after release. The original suite remains responsible for placement rejection, fasteners, welding, locomotion, suspension and cold checkpoint restore.

Independent review identified lost partner tangential movement, stale membership, initial-overlap cast limitations and the empty-hand control distinction. The revised chassis test now requires supported rotation with live gravity and retains its slide and height bounds. Operator acceptance still requires continuous native input trials, particularly awkward joint poses and working against a swinging load. The fixtures stage hardware and some test camera positions. They cannot certify every withdrawal path or control feel.

## Withdrawal measurements

| Series | Baseline | Moving-contact correction |
|---|---:|---:|
| Phased cart trials with separate release and re-grab | 17/24 | 24/24 |
| Largest sampled overlap during those trials | 73.90 mm | 3.68 mm |
| Ordinary physics-timed runs of the original fixture | 9/10 | 10/10 |

These measurements preceded the additional stationary-beam guard. Trial 5 reached 780 mm rearward relative to the starting deck reference, versus 200 mm before. The original ground-cart measurement reached 1.00 m and zero release velocity on both builds. The remaining millimeters of transient overlap occur between ticks and do not constitute a release allowance. Final confirmation still rejects a 0.1 mm flange intersection. Full-suite results and the final guarded run belong to the draft PR.
