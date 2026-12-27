"""Studio inspection of OEM starter parts using the B.7.6 mesh reader.

blender --background --factory-startup -t 4 --python render_models.py -- DIRECTORY
"""
import math
import bpy
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent / 'rd030b76'))
from render_models import light, place, render, setup, studio


def shoots(folder, quick):
    def scene(width, height, floor):
        divisor = 2 if quick else 1
        setup(width // divisor, height // divisor, 3 if quick else 52)
        studio().location.z = floor
        light((1.6, 1.44, .065), 1.5, 45, (1., .93, .85))

    def shot(label, eye, target, width):
        name = ('test-' if quick else '') + label
        render(folder / (name + '.png'), eye, target, width)

    for arm in ('wayfarer', 'pa1', 'ga1', 'ta1', 'ra1', 'ma1'):
        scene(550, 760, -.607)
        place(folder, f'oem_arm_{arm}_right', (0, 0, 0))
        shot(arm, (3, 1.71, .71), (.09, .15, -.238), .905)

    for leg in ('lw1', 'lw2', 'ld2', 'lw3', 'lw2h'):
        scene(480, 840, -.980)
        place(folder, f'oem_leg_{leg}_right', (0, 0, 0))
        shot(leg, (2.4, 2.23, .29), (0, .03, -.484), 1.17)

    scene(870, 665, -.465)
    place(folder, 'oem_fork_right', (0, 0, 0))
    shot('fork', (1.7, 1.90, .90), (0, .65, .02), 2.19)

    scene(1400, 545, -.946)
    place(folder, 'oem_arm_ra1_right_extended', (0, 0, 0), (math.radians(57), 0, 0))
    shot('stroke', (3.4, 1., .61), (.06, .594, -.05), 1.73)


def service(folder, quick):
    # The bay is the original Hall Q layout in the first rack's frame.
    # Keep the settled local poses, masses and fastener islands untouched.
    prefix = 'test-' if quick else ''
    divisor = 2 if quick else 1
    setup(2500 // divisor, 868 // divisor, 3 if quick else 36)
    studio()
    for fixture in bpy.data.lights:
        fixture.energy *= .48
    light((3.8, 1.6, 4.6), 4., 540, (1., .91, .8), (3, 0, .9))
    light((-4., .9, 4.8), 4., 560, (.92, .98, 1.), (-3, 0, .9))
    light((0, 3.2, 4.1), 4., 240, (.83, .91, 1.), (0, 0, .6))
    place(folder, 'station', (0, 0, 0))
    render(folder / (prefix + 'station.png'), (2.8, 12., 4.3), (0, 0, .78), 9.56)

    bpy.context.scene.render.resolution_x = 750 // divisor
    bpy.context.scene.render.resolution_y = 600 // divisor
    light((1.4, -1.6, 2.), 1.4, 48, (1., .85, .72), (1.44, 0, 1.15))
    render(folder / (prefix + 'tray.png'), (2.65, -1.82, 1.96),
           (1.44, -.15, 1.21), 1.32)
    render(folder / (prefix + 'practice.png'), (4.57, 1.18, .92),
           (4.04, 0., .086), 1.06)

    for family in ('LW-1', 'LW-3', 'LD-2'):
        setup(740 // divisor, 790 // divisor, 3 if quick else 40)
        studio().location.z = -.977
        light((1., 2.3, 1.5), 2.4, 155, (1., .95, .91))
        place(folder, 'frame-' + family, (0, 0, 0))
        render(folder / (prefix + 'frame-' + family + '.png'),
               (2.55, 3.3, 1.15), (0, .01, -.09), 2.14)


if __name__ == '__main__':
    args = sys.argv[sys.argv.index('--') + 1:]
    run = service if '--service' in args else shoots
    run(Path(args[0]).resolve(), '--quick' in args)
