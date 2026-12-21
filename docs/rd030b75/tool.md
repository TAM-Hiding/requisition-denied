# Compact tools and driver cycle

Dimensions are local X × Y × Z in millimetres. The bench and Systems Chamber tools use the same physical envelope and retain separate IDs, materials and magazines. The original rear-dock point, 38 × 44 mm grip cross section, loaded mass (3 kg), round inventory, grades and action checks stay in place. The original OC-01 still weighs 0.65 kg and uses its existing crane controls.

| Item | Previous collision box | New collision box | New assembled visual bounds |
| --- | --- | --- | --- |
| Uni-Bolt and Uni-Bolt II | 155 × 236 × 390 | 124 × 189 × 312 | 122 × 186.5 × 286.5 |
| OC-01 | 125 × 85 × 242 | 92.5 × 62.9 × 179.08 | 91.76 × 57.35 × 174.27 |

The nominal linear reductions are 20% and 26%. The OC-01 has guard rails, paired direction keys, a protected stop button and a recessed link indicator. The scale also applies to its antenna, grip center and radii. The clip lips move inward to follow the narrower case. The Uni-Bolt uses the existing physical handle seat and shortens the housing and barrel in front of it. The sight tip is at (0, 71, 115) mm. The working muzzle moves back 64 mm to (0, 42, −126) mm. The collision box center moves to (0, −15.5, 24) mm. Catalog and dock queries use the same envelope. The new boxes fit inside their previous envelopes. Each remains one conservative rigid box, including the empty space beside the handle. Driver travel does not dynamically resize that collider or change a committed fastener.

## What to try

1. Inspect the loaded right thigh socket. Transfer the gun to a deep pouch, move it across the belt, draw, aim and stow. Clip the pendant and observe the link indicator while connecting in the hall.
2. Install a bolt and switch to removal. Look for the yellow contact ring retracting and the marked hex drive reversing. Try a blocked shot and an empty magazine. Neither should start a new stroke.
3. Fire repeatedly and check that the driver returns to rest after the last successful transaction. One driver owns its entire motion. A new success replaces any previous unfinished return. Rejection leaves an existing physical return alone. Immediate storage resets the mechanism before the dock copies the mesh, so the next draw cannot resume a stale stroke.

Acceptance starts a 45 ms, 12 mm compression with 1.6 mm impact chatter, three spindle turns and a spring return by 280 ms. Trigger rejection, empty operation, installation, structural anchoring and recovery have distinct mixer events. Chatter uses timed ticks and engagement sounds. The final cue uses a seat snap or reverse rattle. All reuse the project's original synthesized [equipment samples](../rd020a/audio-assets.md) and existing per-source cooldowns and bus limits. Closely spaced strokes can lose an intermediate tick or the previous return sound. No delayed tasks are scheduled.

## Measured evidence

The isolated tool test exercised 111 checks. It traversed the five legal starting cells and both orientations of the loaded two-cell deep pouch on the worn belt. It checked grip position relative to the belt and agreement with the draw frame. It verified all visual mesh bounds against the collision envelopes and exercised two real test pieces through installation and recovery of the same round. This is a geometry and action check. Inspect forearm and clothing clearance in play, especially at the back. No resting-arm width changes were required by the grip check.

The optional recording uses real-time headless Godot with only the Equipment bus recorded. A scripted tool fires rays through a pair of stock pieces independently of camera and grip tests. The first install and recovery return the same standard round. A rejected ray and dry trigger precede four successful alternating transactions spaced eight physics ticks apart. A development sample peaked at −15.1 dBFS without clipping. It is not a native whole-game mix. In the offline visual replay the actual meshes are arranged for inspection, the left overview is static and the driver inset uses 60 Hz sleeve and rotor transforms recorded with the action. Colors are sampled from materials and studio lighting differs from the game. Captions are explanatory.

On a Godot 4.8 imported checkout with GODOT_BIN pointing to the 4.8 executable, run the second command without fixed FPS to preserve audio timing.

```bash
XDG_DATA_HOME="$(mktemp -d)" "$GODOT_BIN" --headless --fixed-fps 60 -s tests/fixtures/rd030b75/tool.gd
TOOL_AUDIO=/tmp/driver75.wav XDG_DATA_HOME="$(mktemp -d)" "$GODOT_BIN" --headless -s tests/fixtures/rd030b75/tool_audio.gd
```
