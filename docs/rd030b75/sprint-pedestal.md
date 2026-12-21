# LW-2H • Hall N fitting and removal

The Sprint replay uses the full [Hall N](pedestal.md) jig including its loose marked angle, lower support block, sheet, two stowage mounts and Uni-Bolt II. The fixture feeds the normal jig assembler a catalog LW-2H-L, LW-2H-R and `battery_sprint` in the three corresponding slots. The assembled machine measures 137.65 kg before picking up the gun. The battery supplies 7,000 W. Both leg cartridges stay installed throughout. The test checks the power source, connections, mass, leg families and both active knee speed limits after each approach.

Select **Shift+Y** before closing on the work. The [low range](sprint-legs.md) limits each Sprint drive to 360 W and 510 Nm with a 3.4 rad/s command ceiling. This retains both 24 kg cartridges and 360 kg combined support. Early trials with the faster transmission response tipped on approach. The two fully equipped runs showed 6,336 W on the pilot display while holding and sighting. That figure records the machine's requested power allocation, distinct from instantaneous motor work.

## Locked onboard measurements

| Gun | Local forward distance at pickup | Distance at fitting | Gap measured through web after J | Withdrawal | Recovered |
| --- | ---: | ---: | ---: | ---: | --- |
| Right | 0.948 m | 0.711 m | 14.62 mm | 0.299 m | Standard #134 |
| Left | 0.951 m | 0.698 m | 14.39 mm | 0.330 m | Standard #134 |

Distances refer to the backing panel origin in chassis coordinates after settling. Every mated run keeps the free hand loaded while sighting the mark, verifies the serialized round between the angle and panel, checks a blocked second trigger conserves ammunition, releases the work, backs away and removes that same round. Each separate dry run checks the untouched angle’s 40 mm gap refusal and then installs and removes a round through the 130 mm support block.

## Replaying the cases

The opposite gun starts on the mirrored tool rest, with the frame initially rotated 0.14 rad as in the earlier alternate setup. The existing right turn left the panel about 44 mm to the left at pickup. The wrist then aimed into the projecting flange and the trigger reported a blocked muzzle. Changing the forward stop alone failed to resolve it. A 0.10 s left correction before walking brought the panel within 24 mm of center at pickup and gave the wrist clearance. In the shoulder view the old elevation also let the loose lip hide the support. That ray struck the angle 160 mm from the backing, correctly exceeding a 152.4 mm fastener. Lower the view by 0.10 rad for the dry and support checks.

These are scripted Godot 4.8 stable headless runs at 60 Hz. The fixture stages the pilot beside the VC, assembles both variants from parts and steers through input events using live aiming error. The workpiece, gun, grip and legs move under game physics. This test leaves manual construction, identical common-start inputs, native feel and filming open.

```bash
fixture=tests/fixtures/rd030b75/sprint_pedestal.gd
for hand in 0 1
do
  for mode in first follow ind
  do
    for view in onboard chase
    do
      for task in dry mate
      do
        XDG_DATA_HOME="$(mktemp -d)" OPPOSITE=$hand "$GODOT_BIN" --headless --fixed-fps 60 -s "$fixture" -- 0 "$mode" "$view" "$task"
      done
    done
  done
done
```
