# Facility Builder discussion brief

**Integration update** — Both cell interiors now map to the Hall in the [combined candidate](combined.md). The caution below applies to the original standalone drafts.

**Start by making a threshold playable.** Use two disposable rooms with a shared doorway and an elevated landing. Let the designer move a wall, check the opening, walk through with Otis, fly through with OP/01, carry a long part across and return after Continue. That tests the expensive decisions before choosing a map, story or editor UI.

The current Hall tool is a good equipment palette. It can place a lathe, check its footing and keep a doorway clear. A door marker is only a drawing aid. Moving it cannot cut a wall, create a room, register a save location or tell Aurora how to follow.

## What the first design session should settle

| Decision | Suggested starting point | Trial |
|---|---|---|
| Where a floor begins | Give each floor a surveyed elevation and each room a local origin. Store metres, show millimetres where precision helps. | Stack two rooms at the same plan coordinates. Select and spawn on either floor unambiguously. |
| How rooms meet | Pair two measured openings. A single owner builds the threshold, frame and moving leaf. | Check both directions, door swing, headroom and aisle clearance with the intended load. |
| How much stays live | Keep connected rooms in one physics world at first. | Leave a bolted assembly across the seam. Neither half may disappear, duplicate or reset. |
| Which routes to test | Preview actor, machine, stock and service envelopes separately. | Test an operator aisle, probe clearance, duct access and the crane's entire swept path against struts and services. |
| What editing changes | Keep authored placements separate from what happened in play. | Rename a placed item without breaking its bolts. Duplicating it must create a new identity. |

**Current Hall caution.** Both storage cells are walkable. The checkpoint system rejects Otis inside them. Walk back into the Hall before saving. Keep the Hall available as a separate sandbox and keep campaign work on disposable profiles.

The [engineering assessment](campaign.md) covers the actual startup sequence, two reproduced failures, reusable editor components, migration gates and rollback. These are proposals for collaboration. Stage 01 layout, progression, tools and presentation remain open.
