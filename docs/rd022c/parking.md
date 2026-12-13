# Parking, pushing and towing

During an 85-tick walk into the reference cart, Otis moved it **683 mm in Neutral** and **3.5 mm in Park**. Parked wheels still skid, tip and lift under sufficient load. Ordinary walking could barely move the same neutral cart on RD-022B because its 203 kg combined mass exceeded the loose-stock pushing threshold. Supported wheel assemblies can now receive Otis’s existing, finite stance impulse.

## Wheel behavior

A newly commissioned stationary assembly selects Park. A nonzero translation or yaw request releases the brake. Park requests above 0.16 m/s linear speed or 0.18 rad/s angular speed first enter Braking. The lower-speed transition engages a mechanical wheel brake that also works with depleted batteries. Select **N** or **Select Neutral** on the cluster to push or tow. See the [operator controls](control.md) for automatic transitions and save behavior.

Each grounded driven wheel measures the movement of its contact patch relative to the supporting body. Up to 9 mm of elastic tire deflection and velocity damping generate a tangential force at that point. The available force comes from the measured compressive wheel load and the material friction, with a further cap tied to the wheel’s rated torque. The driven diagonal has more grip than the independent roller direction. Lateral scrub has its own limit. When a limit is reached, the wheel slips. External force and torque can unload the tires. A lost contact immediately clears the associated elastic deflection. Caster wheels remain passive.

The opposite tangential reaction goes to a movable support. In a transfer trial, an impulse of 80 N·s on a 300 kg platform moved it 138 mm and the parked cart 143 mm. With all four tires in the air under a two-leg crane lift, holding force fell to **0 N** while the cart rose **1.49 m**. An off-center 175 N·s impulse tipped the parked cart **58.4°** and briefly unloaded all four tires.

## Matched physical trials

Godot 4.7.2, Jolt, 60 fixed physics steps per second. The cart was fabricated by the ordinary Uni-Bolt reference jig. Each pull acted at the chassis center for 55 ticks (0.917 s) after settling on the Engineering Test Hall floor. Distances are horizontal center-of-mass displacement. Brake force is the maximum sum of tangential patch-force magnitudes, so it includes forces opposing rotation as well as translation.

| Axis and sustained load | RD-022B idle travel | RD-022C Neutral travel | RD-022C Park travel | Peak summed brake force |
|---|---:|---:|---:|---:|
| Forward, 120 N | 239 mm | 246 mm | 1.2 mm | 153 N |
| Lateral, 120 N | 239 mm | 246 mm | 2.0 mm | 172 N |
| Forward, 600 N | 1.193 m | 1.232 m | 8.2 mm | 1,042 N |
| Lateral, 600 N | 1.193 m | 1.232 m | 15.5 mm | 841 N |
| Forward, 1,600 N | 3.180 m | 3.285 m | 1.352 m | 1,385 N |
| Lateral, 1,600 N | 3.180 m | 3.285 m | 1.916 m | 853 N |

- Reducing the support’s friction to 0.025 let a 120 N side load slide the parked vehicle 141 mm in 0.75 s. Peak summed brake force fell to 20 N.
- On a bespoke Stage II chassis, an identical 180 N forward pull lasting one second moved the parked vehicle 1.36 mm and the neutral vehicle 314 mm.
- A second powered reference cart pulled the neutral cart through a Jolt pin-joint drawbar used by the test. Both traveled 0.882 m in 100 ticks. At the final observation, the trailer’s propulsion and parking brake each applied 0 N.
- A Park request at 1.37 m/s first selected Braking, then selected Parked after approximately 0.9 s. The measured post-engagement speed was 0.059 m/s. The parking brake’s finite forces permitted the remaining motion to settle.

Separating the controller or removing the last powered wheel during Braking cancels the pending Park request. Both cases passed same-tick checkpoint capture and validation, and the detached parts stayed neutral as they slowed. The dedicated parking suite passed 102 checks.

The [accepted comparison](parking/accepted.json) and [candidate measurements](parking/candidate.json) include displacement, speed, traction utilization, grounded wheels, propulsion and parked-lift results. [Fabrication contact measurements](mating.md) cover actual held plates and J alignment against parked and neutral chassis.

```sh
godot --headless --fixed-fps 60 --script tests/validate_vehicle_parking.gd -- --metrics=/tmp/parking.json
```
