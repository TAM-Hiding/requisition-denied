# GA-1 Grappler

## Try it in the Hall

1. In the Development catalog open **Hall Jigs → S · Grapple lane → Deliver Hall Jig**. Start on an empty central pad. This supplies a bolted RF-II with two GA-1s, LW-2 legs, BP-II S, VC-1, survey head and a loose SB-4 bin. Q shares the lane and case, with the Grapplers initially on RS-1 instead. The green stripes overhead mark the hoist points.
2. Pilot the frame through its VC-1. Use Z until the steering readout says **Independent**. Select the left Grappler with Tab. Aim down at the SB-4 lid in the yellow floor marks and tap G to anchor, then I to reel. Tap X after the bin has moved clear of the marks, before it reaches the arm. A cable running into the arm will snag and open.
3. Level the view and walk forward along the central aisle. Stop with the feet about a third of a metre before the yellow deck edge. Take short walks with a pause between them if the frame pitches. Pulling horizontally from the delivery pad can topple it.
4. With both GA-1s installed, look up. Aim at the **underside** of the left stripe and tap G. Tab to the right drum, aim under the right stripe and tap G. Two separate lines should run upward. Hold Shift for each paired command. Tap Shift+I to hoist and Shift+E to brake when both feet clear the lip, about 0.9 s or 1.4–1.5 m of paid cable in the S setup. Allow the swing to settle. Tap Shift+X to lower and release. Confirm both lines clear, feet on the deck, no support needed.
5. Exit the pilot. Clear the central pad and bin marks, then order S again for fresh hardware. The existing beam and deck remain in place. Prior stock stays in the world. Alternatively, move the original bin back to the yellow marks. The exercise changes no progression state.

**Use two overhead lines for this landing.** A single offset GA-1 opposite a TA-1 retrieved the case and raised the frame, but induced substantial roll. On the asymmetric test the frame had inclined over 13° after only 77 mm of hip rise. It is unsafe to count on a level landing that way. A continuous mixed-limb approach also tipped on one trial. Short stages of about 1.3 s followed by 0.75 s rests reached the lip.

## Commands and limits

| Default input | In player mode with a GA-1 selected |
| --- | --- |
| G | Fire at the visible surface under the reticle. The real fairlead must also have a clear path. |
| I / K | Latch wind-in / pay-out. The same key again brakes that drum. |
| E | Engage the passive brake. The cable remains anchored. |
| X | Pay out under motor power until there is slack, then unlatch. At full travel, an unsupported load stays on the brake. |
| F | Immediately disconnect the selected line, even under tension. This can drop the load or frame. |
| Tab | Select the other arm without changing the first drum's anchor, motion or brake. |
| Shift + I / K / E / X | Apply the command to attached drums on the same assembly. Each retains its own stroke, power and load limits. |

The OEM input bindings provide the drum keys. Engineering mode, focus loss or leaving the pilot cancels drive commands and brakes both drums. No motor command resumes on reconnect or Continue. When the last source goes offline the pilot drops and each brake remains mechanical. Restore pilot power to command a release. A disconnected limb, vanished target, snag or excess payout beyond the clutch travel drops the line without applying a final impulse.

Each installed GA-1 draws 2 kW when commanded through the shared bank. A shot needs at least 500 W. Partial supply scales the maximum reel speed. Full supply gives 0.75 m/s against 2.2 kN at 82.5% efficiency. The nominal 225 kg rating is rounded. Impacts, acceleration and off-axis loading reduce useful payload. The working stroke is 0.23–8.00 m. The clutch sheds excessive tension, stops powered winding and pays out to the current span when necessary. At full extension more than 65 mm of excess stretch trips the disconnect.

The flight model is an immediate reticle hit. A local point on the actual struck article follows that article across translation, rotation and changes of compound root. Shots more than 30° above the arm's horizontal use the top exit. Other shots use the forward guide. The line solver uses endpoint velocities, rotational inertia and unilateral impulses on the two solver bodies. Static support takes the reaction. The line may go slack or swing. The curved slack rendering is illustrative. Any obstruction along the straight tension path opens the line. There is no pulley routing or OC-01 input change.

The optional `entities.grapple_lane` flag rebuilds the fixed, non-fastenable fixture on Continue. A connected GA-1 stores `oem.line` with target identity, local point, paid metres and fairlead choice. Unresolvable, overextended or occluded attachments fail open on the first live step. There are no stored impulses, camera commands, velocities specific to the cable or duplicate cargo records.

## Reproduce

Run from the project root using a temporary profile, Godot 4.8 stable and Jolt at 60 Hz after editor import.

```sh
godot --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b77/grapple.gd
godot --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b77/grapple_limits.gd
godot --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b77/grapple_mixed.gd
```

The automated S run uses the production order and pilot with scripted mouse and key events. It moves the 1.9 kg SB-4 about 0.84 m and raises the 129 kg machine onto a 260 mm deck. Both drums plus legs, optics and controller draw 4,730 W. The test simulates depletion during payout and restores the previous charge before saving. Continue retains both passive lines. After release the script checks a physical shoe contact, upright posture and a second Hall S delivery.

The limits run stages a four-wheel reference cart in the adjacent aisle, inserts a physical obstruction and removes a shoulder bolt. It also tests the solver directly with two equal free blocks and a 5 t casting. The mixed run uses Q's bolted carrier and battery with GA-1 and TA-1 preselected, omitting the spare racks. It checks emergency release during swing. These are scripted engineering checks. Human aiming, control timing, visibility, recovery and feel remain open for native review.
