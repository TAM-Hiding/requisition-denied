# RD-020 · Soft Reality

The Hall’s west personnel bench was the RD-020 visual benchmark. The [six approved RD-026A models](../VISUAL_STYLE.md) now set the production standard. Walk around the end of the bench, look up from the tools to the coolant return, then turn toward the far mezzanine. The near view should explain how the cabinets, motor and pipework were made. The wide view should suggest a plant with more infrastructure than the visible workshop could possibly need.

[Eleven matched before-and-after views](review/comparison.md) · [Machinery detail comparison](review/machinery-details.webp) · [Industrial asset catalog](../rd020-industrial-kit.md) · [Performance measurements](review/performance.md)

## Art direction for the next bay

Use a broad, quiet surface with one or two construction details that explain the part. Put a return flange on a cover, machine a bright contact face into a dark casting, and interrupt a long conduit run with a supported bend. Spend silhouette detail on what Otis touches. A handwheel, a fold or a chamfer should still read from a few metres away. Keep the shop floor clear for fabrication.

The reference direction combines the institutional scale and awkward accumulation of Portal 2 with the readable, serviceable equipment of Tin Can. The assets in this change are original, generated in Godot from geometry and solid-colour surfaces. Build local assemblies that make mechanical sense, then connect them in a space whose ultimate purpose remains uncertain. Reserve bureaucratic language for the places where an operator expects a sign.

| Finish | Examples and application |
| --- | --- |
| Graphite, slate, teal and olive painted steel | Beam webs, structural shoes, service covers and cabinet bodies. Vary adjacent assemblies and keep a consistent finish across each one. |
| Ivory and cream enamel | Instrument and character shells, diffuser frames. A small radius catches the light and defines the edge. |
| Cast and machined metal | Housings and motor bodies use the rough casting. Use brighter, smoother metal for coupling faces, shafts and exposed hardware. |
| Plastic and rubber | Instrument surrounds, handles, seals and cable. Reserve the darkest surfaces for openings and separation lines. |
| Concrete and light concrete | Slabs and wall masses. Use joints, plinths, equipment feet and changes of plane to describe construction. |
| Industrial yellow and red | Staging marks, controls, equipment identity and mechanical warnings. |
| Sky lens, warm lamp and cool lamp | Local illuminated windows and diffusers. Keep the illumination broad enough to read without bloom. |

Request a shared immutable finish with `FacilityPalette.get_surface(key)`. Duplicate it for a stateful indicator. Shared meshes use metres, Y up and the host’s local coordinates. A skin follows its equipment parent, hinge or articulated joint. Preserve its collision surface, datum, ownership and persistent ID when changing the render mesh. Keep equipment names and capacity plates close to the part. Repeated high-level services draw in local instance batches. The independent crane-clearance checks can still inspect the dimensions of individual authored structural pieces.

### Where the extra triangles went

These are visible model triangles on the matched live nodes, excluding labels and collision. The generator row includes its cover and cartridge. The primitive lathe, mill and cartridge required new silhouettes that exceed the initial 30% per-asset guideline. The generator cover keeps its physical outline and places most of the extra detail in the surrounding housing.

| Model | RD-019 | RD-020 |
| --- | ---: | ---: |
| Generator, assembled | 1,884 | 6,656 |
| Generator cover | 1,716 | 1,860 |
| Removable power cartridge | 12 | 924 |
| Engine lathe | 184 | 2,404 |
| Vertical mill | 312 | 2,088 |
| Two-leaf locker | 144 | 1,072 |

The generator, cartridge and machine bodies batch their finishes. In the matched close views the lathe drew in 203 calls across the frame, down from 499, and the exposed cartridge view in 41, down from 134. Whole-frame cost also depends on visible geometry, lights and viewport coverage. [Machinery views](review/machinery-details.webp)

## Lighting choices

**Shift lighting** pairs a warm west maintenance wall with cooler high-bay light and a low-density haze across the full Hall. Fixtures have pressed housings, twin diffusers and a wall-supported lamp at the bench. Enamel and shafts pick up broad sky reflections. **Overcast lighting** gives a more neutral, evenly filled view. **Economy lighting** keeps the working lights, removes the Hall fixture shadow passes and fog, and disables redundant center lights. These presets are available in **Settings → Visuals → Facility lighting**. Use **Save settings** to keep the choice across launches. Existing mechanical settings import with Shift lighting and world saves retain their original version.

The game remains on OpenGL Compatibility. The reflection uses a small shared sky radiance map. The scene uses direct fixture lighting and ambient fill. Screen-space antialiasing was trialled and the Compatibility renderer rejected it. The shipping preset uses the existing viewport antialiasing configuration. Cut the cost of repeated steelwork with spatial batches and restrict shadow casting to selected overhead fixtures. Avoid adding a post-processing pass when better placement or broader light would describe the same geometry.

## Play it on Linux

```sh
cd ~/requisition-denied
git fetch origin
git switch feature/rd-020-visual-identity
packaging/linux/install
packaging/linux/launch
```

1. **Continue saved world** on an existing RD-019 save. Check a tool’s return holster, the contents and door of a locker, a damaged panel and an attached crane load. Save at the terminal, quit completely and Continue from the desktop entry. [Pre-overhaul fixture and compatibility checks](world-compatibility.md)
2. Walk the west personnel bench, mezzanine and generator. At ordinary play distance, read a plate, distinguish steel from rubber, find the bent corner, and check that the lit floor still shows loose stock. Try all three lighting presets from the same position.
3. Press **C** for centered exterior view. Hold **MMB** and walk past a workbench. Cycle the optional shoulders with **Shift+C**. Try grabbing a close tool in each view and operating the crane while MMB is assigned to it.
4. Watch Otis wind up, make contact and recover from a hammer strike. Inspect the wrist, elbow and right-thigh holster while moving, climbing and jumping. Check that Aurora’s bright lens remains readable as she turns and her optic shake stays occasional.
5. Attempt to rig an assembly intentionally bolted to the floor. The connection feedback should identify its support. Test loose round tube separately from solid flat stock. [Aurora optics and fabrication measurements](aurora-and-fabrication.md)

[Exterior hammer motion](hammer-exterior.webp) · [First-person panel impact](hammer-flange.webp)

## Characters and tool motion

Otis’s hand geometry is 12% larger. The grip anchors and finger clearances are tuned for the existing tools. C enters a centered, elevated exterior frame. Shift+C cycles its side offsets. The hammer arc uses elbow flexion during windup, modest shoulder travel, a faster extension into contact and a controlled return. A live panel test brought a four-strike bend down one step per strike. The sightline and range are checked again at contact. Stationary and moving jumps vary their leading limb and tuck, while the physical jump and climb rules remain unchanged. Aurora keeps her existing flight, assignments, contact cooldown and articulated attention. A broad sky-blue optical surface replaces the visible pupil.

## Integration

The base is the operator-accepted RD-019 commit `2500a8de40acc83725310f086f6cc23c31858b81`. At the start of RD-020, #20 (moving platforms), #21 (equipment), #22 (maintenance), #23 (Aurora) and #24 (world persistence) were open drafts. The #24 integration history already contains the approved locomotion conflict resolution. RD-020 stacks directly on #24. Landing remains a separate decision, in dependency order.

The visual work adds no paid assets or external modelling dependency. The release gates are the consolidated regression suite, restoration of a real pre-overhaul world in separate processes, and graphical review on Linux. The development captures use software rendering. Frame pacing, perceived density, hammer feel, aiming and sign readability on the Dell G16 still need operator judgment.
