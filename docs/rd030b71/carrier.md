# M · Service carrier

Order **Hall Jigs → M** at the Engineering Test Hall with the striped delivery pad clear. The four-wheel carrier arrives facing two steel plates on separate feet. The forward dock already contains a loaded Uni-Bolt II. Leave the vehicle parked for the first shot.

1. Stand beside the VC-1, tap **E**, then choose **Pilot Machine**. The VC is on the right of the arm when facing the plates. Look slightly down and right at the first plate and tap **E** to inspect it.
2. Press **T** to see the dock and supply rack. Close with **T**. Press **1** once. The resting MA-2 is lined up to grip the tool. Check for the magazine readout.
3. Hold **RMB** to check **Ready to install**. Press **LMB** once. The tool fires down its physical barrel. The supplied setup already points at the work. A second shot at the same point will be obstructed.
4. Press **B** for one replacement round. Tap **R** for removal, then **LMB** at the same spot to recover the original bolt. With a full magazine the recovered round goes into reserve. Release **RMB** and press **1** to secure the tool. **G** lets go in the world, so use **1** when you want it stored.
5. Reverse with **S**, stop, then press **Esc**. Save and Continue. Check the carrier's dock, magazine and reserve. To detach the loaded dock, remove its single mounting bolt near the rear corner. Its contents stay with the dock.

## What was fabricated

All 19 articles use stock recipes. The machine has four MW-I wheels, BP-I, VC-1, one camera stalk and one MA-2 on a 750 mm plate. A 1,250 mm flat bar joins the deck, a rear 750 mm counterweight plate and an ER-6 rail. A UD-1 and MR-3 bolt to the rail. The UD-1 holds the 3 kg tool. Two other 750 mm plates each have a 220 mm solid block bolted on as a foot. The carrier has no attachment to either target before firing.

For a custom build, mount the dock so the tool's rear face is reachable by a real jaw from behind. The long axis faces along dock local −Z, with the marked side up. On M, the dock center relative to the front deck is 95 mm right, 19 mm up and 966 mm forward. The shoulder flange is centered 9 mm above the deck center and 110 mm forward, turned 158° about vertical. The carrier's resting wrist faces forward. The dock opening leaves about 25 mm from the grip datum to the rear of the tool. M uses the original shoulder and jaw geometry. An earlier prototype tipped forward, so the rear plate is important.

## Slot behavior and limits

- A number selects the corresponding mounted container. An empty selected jaw draws the first stored item. A loaded jaw offers its held article to that container. Select another arm with **Tab** if necessary. Pressing a number during a pending reach cancels it.
- Two **Shift + number** selections swap positions in the current pilot session. New mounts appear in serial order. The first nine positions have number keys. Detachment, power loss and session exit invalidate the corresponding references.
- The ER-6 contributes one slot per clipped attachment. The MR-3 supplies matching rounds when the feed face is visible from the jaw, within 270 mm and facing it. This models a short feed path. Loose and crane-suspended modules do not supply the hotbar.
- The system uses the existing container packing and item identity rules. Drawing exposes the original body at the dock or container mouth after testing its occupied volume. A jaw ray must still acquire that body. Failure restores the previous manifest. Stowing uses the same opening with a short clear handoff and finite alignment tolerance. Packed contents are abstracted while secured. Bin and pouch access is first-item only through the hotbar.
- The hotbar requests physical reach in the selected arm plane. It cannot plan a path around another attachment. If a loaded hand misses, clear the opening or approach from the handle side. Check the jaw's working plane before drilling a custom mount. A bolted module can be connected electrically and mechanically yet still be unreachable by the jaw.

## Headless evidence

The carrier fixture pressed the Hall terminal buttons, staged Otis beside the delivered VC, used the reticle-gated context dispatcher and pressed the Pilot button. Godot's headless display cannot capture the mouse for Otis. After entry, keys and mouse events went through the viewport input route. No joint jog, tool setup, plate placement or manual change to the camera transform was used during piloting.

The fixture passed 47 checks per run at fixed render rates 30, 60 and 120 FPS, with chassis seeds 30, 60 and 120 respectively. Physics ran at 60 Hz. The extra checks cover slot swaps, refusing a stow into a full dock and drawing only from the second machine after a control change. The measured machine mass changed from 174.17 kg to 171.17 kg on draw and returned on stow. The shot reduced the magazine from 20 to 19. Reload reduced the rack from 60 to 59. Removal recovered the original serial. The loaded vehicle traveled 1.115 m in the reverse trial. A fresh facility restored the stowed tool, its 20 rounds, recovered serial and the 59 remaining rack rounds.

After restore the test bolted an additional loaded dock behind the shoulder, tried and failed to draw it, then detached it with its contents intact. A solid obstacle blocked the forward draw. After clearing that obstacle, the arm drew the tool and retained it through removal of its dock. Loss of power released it as an independent world body. These tests do not establish native aiming feel or ease of hand fabrication.

Run from an imported project with GODOT_BIN set to the absolute Godot 4.8 executable used by the desktop launcher.

~~~bash
for rate in 30 60 120; do
  TRIAL="$rate" XDG_DATA_HOME="$(mktemp -d)" "$GODOT_BIN" --headless --fixed-fps "$rate" --script tests/fixtures/rd030b71/carrier.gd
done
~~~
