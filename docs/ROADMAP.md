# Requisition Denied development roadmap

2026-12-20 · [B.7.5 frame controls, OEM previews and measured parity gaps](rd030b75/README.md)

2026-12-20 · [B.7.4 embodiment, contact traces and native checks](rd030b74/README.md)

2026-12-20 · [B.7.3 walking work bay and verification](rd030b73/README.md) · [B.7.4 through E follow-ups](rd030b73/backlog.md)

This is the operator-approved development sequence. Reference it in future work orders. Major changes to scope or sequence require explicit operator approval. Minor corrective passes may address demonstrated problems within a milestone.

| Milestone | Objective |
| --- | --- |
| RD-023A | Aurora refinement and interaction reliability |
| RD-024 | Grab V1 and physical locomotion |
| RD-025 | Remote observation probe |
| RD-026 | Visual benchmark and character redesign |
| RD-027 | Repository consolidation and Windows/Linux readiness |
| RD-028 | Universal control clusters, power and physical assembly architecture |
| RD-029 | Welding and permanent fabrication |
| RD-030A | Modular robotic component design and mechanical interface standards |
| RD-030 | Robotic chassis, damage and physical identity transfer |
| RD-031 | Stage 01, the first complete authored playable stage |
| RD-032 | Stage 01 audit, refinement and acceptance |
| Subsequent | Additional stages, procedural cells and expanded gameplay systems |

## RD-030B operator candidate · 2026-12-13

[Functional articulation, manipulation and locomotion](rd030b/README.md) builds on the accepted OEM designs and [RD-030A.1 seam correction](rd030a1/README.md). Test the powered Hall rigs and fabricated ski machine. Round-stock welding and active adhesion remain open. RD-030C follows operator review.

## RD-030A candidate · 2026-12-13

[OEM components and inspection rigs](rd030a/README.md) await operator design acceptance. Powered bench poses and onboard optics establish the test interfaces. RD-030B covers functional articulation, manipulation and locomotion. RD-030C covers damage, repair and physical identity transfer. Neither follow-on is implemented here.

## RD-029A candidate · 2026-12-13

The [LF-01 welding trial](rd029/README.md) now uses guided, speed-limited strokes and a heavier cart. RD-029 (`eb2c4df`) was accepted in native Linux playtesting. RD-029A awaits operator review. The next checkpoint is RD-030A, modular robotic component design and mechanical interface standards. Identity transfer, robotic articulation and Stage 01 construction remain deferred.

## RD-028 candidate · 2026-12-13

The [machine architecture](rd028/architecture.md) builds on merged RD-027C (`939cda4`). The [Hall trial](rd028/README.md) is ready for operator review. RD-029 welding and permanent fabrication follows acceptance. No welding or identity transfer is included.

## RD-027C checkpoint · 2026-12-13

Godot **4.8 stable** (`6b1d9928d`) is adopted for Linux-first development after native operator acceptance. The [consolidation handoff](rd027c/handoff.md) carries the accepted `81b09a0` history and the [six canonical asset benchmarks](VISUAL_STYLE.md). PR #36 merged the handoff into `main`.

Rotation-axis locking and oversensitive placement remain fabrication cleanup under [Issue #30](https://github.com/TAM-Hiding/requisition-denied/issues/30). Native GPU benchmarking, Forward+ evaluation and intermittent ObjectDB exit warnings remain open. Continue intermittent Windows tests until comprehensive RD-032 acceptance.

## Classifying new work

| Classification | Disposition |
| --- | --- |
| Critical blocker | Correct a failure that prevents safe or reliable milestone use. |
| Current milestone requirement | Implement and verify it against the approved work order. |
| Minor corrective improvement | Keep the change local and record the observed problem. |
| Deferred gameplay feature | Record it in the backlog for the relevant milestone. |
| Architectural conflict | Document the conflict and obtain a direction before changing the roadmap. |
| Unapproved scope expansion | Record the proposal for operator consideration. |

A milestone is done when it functions within its approved scope, passes meaningful acceptance criteria, has no known critical blocker, works with accepted systems and is documented for the next developer. Minor imperfections can stay in the backlog.

## Authored stages

1. Plan the design and objectives.
2. Block out the space.
3. Implement the functional gameplay.
4. Audit the design and playability.
5. Develop environment art, lighting and audio.
6. Audit technical behavior and correct reliability issues.
7. Conduct operator acceptance.

Stage 01 is the vertical slice. Later stages reuse its conventions. Operator acceptance can authorize the next stage while commercial-release polish remains in the backlog.

## Deferred work relevant to Grab V1

Rope traversal, independent hands, taglines, fall damage and specialized rigging equipment await separate approval. The provisional rope layout uses A/D to climb and W/S to swing with mouse-selected heading. The authored zero-gravity room, awakening and timed gravity restoration belong to Stage 01.
