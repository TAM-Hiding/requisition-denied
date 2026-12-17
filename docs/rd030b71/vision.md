# Optics and pilot handoff

**Mouse look moves the optical assembly.** Use Q/R or the left/right arrows for deliberate body turn. While operating a Uni-Bolt, use the arrows because R selects tool mode. The view's horizontal heading sets travel when a fresh movement direction is pressed. Looking or switching optics while holding W leaves that command on its current heading. Release and press W again to travel along the new view. Y toggles body-relative travel. Engineering mode starts body-relative.

## Installed units

| Package | Vertical field | Draw | Optical function |
| --- | ---: | ---: | --- |
| OC-1 stub | 65° | 3 W | Compact visible |
| OC-3 stalk | 73° | 4 W | Visible, raised viewpoint |
| OH-I survey | 86° | 6 W | Wide |
| OH-II service | 65° | 11 W | Visible and UV service ink, 3 m maximum |
| OH-III mill | 38° | 18 W | Telephoto |

All five have continuous azimuth and ±82° elevation relative to the mounting flange, with a maximum slew of 270°/s per axis. A cassette and pupil move under the pan and tilt bearings. Compact cameras use a small forward-pivoting cartridge inside the existing clearance envelope. Catalog dimensions, mass, mounting pads and electrical ratings stay unchanged. The sweep is a conservative collision proxy. Gimbal motor transients and reaction torque are not modeled separately.

Ctrl+1 through Ctrl+0 select registered optics. Ctrl+Tab returns to primary. Switching away leaves the last physical angle on each unit. Returning starts from that angle without replaying any unfinished mouse command. The look pose remains in the running scene even after exit. Continue recreates optics from their original saved mount and bench pose settings. Free look angles, camera selection, tool zoom, travel-heading preference, chase and operator input are transient.

Use C for chase and the wheel to zoom. In normal mode the camera looks past the shoulder so the crosshair can clear the chassis. Engineering mode retains centered orbit and F-assisted aim. RMB zoom with a correctly held Uni-Bolt scales the vertical field and sensitivity by 0.68. Chase never illuminates UV ink. The independent OP/01 probe retains its full quaternion yaw, pitch loops, bank, inspection mode and separate flight controls.

## Sight and handoff

The common sight query casts from the live pupil onboard. In chase it verifies the reticle hit again from the installed eye. Both paths keep plates, masts, flanges, targets and walls in the test. The query can step inside the selected lens's marked sweep proxy without excluding its whole fabricated assembly. Jaws and tools must still reach their own contacts. Looking down at maximum pitch can reveal the flange or chassis. Mount an optic near an edge or use a stalk to improve clearance.

The probe and OEM controls share the same input handoff guard. Entering and leaving clears global actions. Held-key repeats and releases from the old owner cannot operate the next one. A fresh press is accepted. Detaching the active optic, losing battery power, leaving the session or losing focus returns control to Otis. Reconnect to a surviving optic explicitly.

## Headless checks

The gimbals fixture runs 291 assertions. It bolts each package to a stationary bench and a four-wheel carrier with a live VC-1 and BP-I. It drives look through viewport events and checks upper and lower stops, both yaw directions, overhead inspection, floor sight, wall obstruction, refusal to grip without hardware, chase line of sight and independent orientation. The two-camera drive also exercises held input, detachment, reacquisition, focus loss and fresh Otis commands. The two carriers exercise stationary and rolling hardware. The dedicated arm and tool fixtures cover physical acquisition.

Run from an imported checkout with GODOT_BIN set to an absolute Godot 4.8 executable.

```bash
XDG_DATA_HOME="$(mktemp -d)" "$GODOT_BIN" --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b71/gimbals.gd
```

The RD-030B.1 head fixture checks simultaneous walking, steering and tilt. RD-030B.7 camera retains the zoom, collision and engineering orbit checks. The existing RD-025A optics and input lifecycle tests exercise probe pitch loops, input handoff and Continue. Camera comfort, the appearance of the moving cassette and freehand acquisition still need native review.
