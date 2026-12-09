# Aurora in the Engineering Test Hall

For current flight physics, equipment and maintenance changes, see the [RD-018A playtest guide](rd-018a-playtest.md).

Start **Engineering Test Hall**. Look beside the personnel equipment bench for a cream-colored probe with a cyan optic and four swept antennae. Give her a few minutes while you work. Try the crane, open a locker, or service the auxiliary generator. An event can interest her even when she has nothing to say.

Aim at Aurora and tap **E** for her context menu. **Wait here** holds a station. She gives way to traffic and returns once it clears. **Follow me** establishes a loose escort. She can stop to examine equipment. **Return to me** recalls her during a following activity. **F3** shows her activity, target, desired position, recent event and time spent obstructed. Walk through the personnel doorway to see her cross under her own power.

## Equipment and storage

- Press **2** before wearing the belt to draw the red Uni-Bolt II from Otis's right thigh. Press it again to dock the same tool. With the socket empty, the original Chamber Uni-Bolt also fits. The tool tracks the articulated thigh at its original scale.
- Open **T → Right thigh** to draw, dock or change the numeric binding. The socket is always available. The belt now has two more free mounting cells. Inspect the stance and hardware with **C** or rotate Otis in the inventory view.
- Open both cabinet doors to see their opposing hinges. Separate lockers have a central divider. An unobstructed door can reach 115°. Otis and nearby objects can limit travel.
- Open the bench maintenance box. Hover over the loose cover plate for its mass and condition. Right-click it for detailed inspection including the part ID and size. Hold and drag the right button to rummage. Lift the plate to reveal the gauge underneath.

Continue reads equipment checkpoint versions 1–3. The legacy Uni-Bolt holster becomes the integrated socket, whether it was mounted, carried, packed or on the floor. Its contents and the player's original key bindings follow it. A tool already in hand stays in hand. The restore message explains the move. Aurora's assignments, interests and conversations last for the current session.

## Original RD-018 flight model

At the RD-018 baseline, Aurora's sealed chassis, segmented shell, optical gimbal, lens and vanes are procedural meshes. Her collision body is visible to interaction rays. Flight sweeps a separate clearance sphere through the physical world. Nearby moving objects and carried tools can interrupt station-keeping. Her controller applies acceleration and braking and abandons blocked approaches. She applies no physical impulses to the crane, Otis or stock.

The behavior controller uses a short list of recent targets, priority and cooldowns for nearby events, authored points of interest from the live Hall layout, and a doorway waypoint for room changes. Locker openings, repeated hammer strikes, a sheared fastener, and crane travel can change what she examines. Subtitle variations share a global cooldown. Flight, orientation and speech run locally.

The prototype knows the Hall and Systems Test Chamber. Dense clutter can delay a route or cause Aurora to abandon it. She may temporarily fall behind. Wait, Follow and Return are available. Assigning a particular object for inspection, operating machinery, voice, and body swapping are deferred.

## Graphical playtest

Two uninterrupted X11 sessions of 186 seconds exercised the crane, storage, maintenance and room changes. Aurora flew 82 m and 74 m, respectively, with three transmissions in the first session and two in the second. In the reviewers' judgment, the pauses and moving optic made it possible to read what she was watching while continuing work. In a separate incoming-load test she yielded to a 60 kg body and returned to within 0.12 m of her waiting station after it cleared.

| Aurora | Chassis and storage |
| --- | --- |
| [Forward optic and shell](aurora/probe-chassis.webp) | [Right-thigh socket](aurora/otis-right-thigh.webp) |
| [Independent investigation](aurora/independent-investigation.webp) | [Relaxed standing pose](aurora/otis-standing.webp) |
| [Hovering beside Otis](aurora/otis-and-aurora.webp) | [Opposing cabinet doors](aurora/opposing-cabinet-doors.webp) |
| [Contextual transmission](aurora/communications.webp) | [Hover identification](aurora/container-hover.webp) · [Detailed inspection](aurora/container-inspection.webp) |

Run the consolidated suite with `bash tests/validate.sh` under Godot 4.7.2. The dedicated Aurora suite exercises independent flight, commands, event filtering, room transitions, moving-load clearance, socket ownership and a checkpoint recorded on RD-017.
