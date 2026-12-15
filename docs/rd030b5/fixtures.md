# Hall handling trials

Start a fresh Engineering Test Hall session with OC-01 at its initial position. Press **E** at the robotics development station or scrap rack, select **Hall Jigs**, choose a row and press its delivery button. **Esc** returns to the hall. The jigs create real equipment, consume article slots and leave the parts in the world. Use a fresh session per trial or clear the pad before ordering again.

Aim at the part. Hold **Shift+G** empty-handed or **G** with the Uni-Bolt equipped, then release the keys. Wheel adjusts distance. Middle-drag rotates. Tap **G** to place or **Esc** to abandon. Tap **G** to release a supported part before fastening. With the Uni-Bolt equipped, use **R** for removal and click the bolt head.

## A · Suspended cart

**Rig and lift cart** connects both eyes and requests nine normal hoist steps. Leave the floor below the starting hook clear. A busy crane, damaged hoist or displaced hook can prevent delivery. Wait for the wheels to leave the floor.

Approach the end opposite the controller. Crouch to see the upside-down BP-II between the rails. Remove its single upward-facing fastener from below and recover the fallen pack. With its flange up, move it between the rear wheels and press against the deck. Middle-drag diagonally, ease down, then pull straight back through the center gap. Place and immediately grab again. If a swing knocks it free, let it settle and retry. Pull toward a tire to check genuine obstruction. Try **Esc** while blocked. Both straps should stay connected.

## B · Heavy stock and LD-3 pair

One loose leg rests partly on three bolted plates. The opposite hand lies on the floor. Try the cartridge, links and foot. Clear the loose legs and grab the plate stack. Push, pull sideways, yaw and pitch from two viewpoints. A corner can rise while the weight remains supported. A high aim should never leave the stack floating.

## C · Mating surfaces

Try a loose plate, angle flange, square tube, triangular gusset and OC-1 camera foot against the larger plate. Compare free drag, **B** axis assistance and **J** face mating. Seat a flange, aim through it into the plate, install one fastener, remove it and pull away. Try the other flange and approach from an obstructed angle.

## D · Powered service biped

This is the existing powered service biped jig with articulated head. Inspect its controller, pack, head and limb bolts. Remove one module at a time and reinstall it. Support the body before detaching a load-bearing leg. Check power and optics again after reassembly.

## Automated setup check

Run `godot --headless --fixed-fps 60 --script tests/fixtures/rd030b5/hall.gd` from the repository root. This exercises the panel signals, real delivery, two-point hoist, battery disconnection, stock and powered biped. Manual trials above cover operator input and handling feel.
