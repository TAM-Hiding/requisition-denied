"""Offline Cycles review of the Godot surfaces exported by models.gd.

blender --background --factory-startup -t 4 --python render_models.py -- DIRECTORY
"""
import json
import math
import sys
from pathlib import Path

import bpy
from mathutils import Vector

MATERIALS = {}


def linear(hex_color):
    return tuple(((b / 255 + .055) / 1.055) ** 2.4 if b > 10 else b / 3294.6
                 for b in bytes.fromhex(hex_color)) + (1.,)


def material(color, roughness=.55, metallic=.025, emission=0.):
    key = color, roughness, metallic, emission
    if key in MATERIALS:
        return MATERIALS[key]
    surface = bpy.data.materials.new(color)
    surface.use_nodes = True
    shader = surface.node_tree.nodes["Principled BSDF"].inputs
    shader["Base Color"].default_value = linear(color)
    shader["Roughness"].default_value = roughness
    shader["Metallic"].default_value = metallic
    shader["Emission Strength"].default_value = emission
    shader["Emission Color"].default_value = linear(color)
    MATERIALS[key] = surface
    return surface


def xyz(flat):
    return [(x, -z, y) for x, y, z in zip(flat[::3], flat[1::3], flat[2::3])]


def load(path, parent=None):
    """Map (Godot body index, relative mesh path) to Blender surface objects."""
    objects = {}
    for section in json.loads(Path(path).read_text()):
        points = xyz(section["points"])
        indices = section["indices"] or range(len(points))
        # Godot front-face winding is clockwise, Blender's is counterclockwise.
        faces = list(zip(indices[::3], indices[2::3], indices[1::3]))
        mesh = bpy.data.meshes.new(section["part"])
        mesh.from_pydata(points, [], faces)
        mesh.update()
        if section["normals"] and len(section["normals"]) == len(section["points"]):
            mesh.polygons.foreach_set("use_smooth", [True] * len(faces))
            mesh.normals_split_custom_set_from_vertices(xyz(section["normals"]))
        obj = bpy.data.objects.new(section["part"], mesh)
        bpy.context.scene.collection.objects.link(obj)
        mesh.materials.append(material(section["color"], section["roughness"],
                                       section["metallic"], section["emission"]))
        if parent is not None:
            obj.parent = parent
        objects.setdefault((section["body_index"], section["path"]), []).append(obj)
    return objects


def empty(name):
    anchor = bpy.data.objects.new(name, None)
    bpy.context.scene.collection.objects.link(anchor)
    return anchor


def setup(width=1600, height=1000, samples=8):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    MATERIALS.clear()
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = samples
    scene.cycles.max_bounces = 3
    scene.cycles.use_denoising = False
    scene.render.resolution_x = width
    scene.render.resolution_y = height
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = 'PNG'
    scene.view_settings.view_transform = 'AgX'
    scene.view_settings.look = 'AgX - Medium High Contrast'
    scene.world = bpy.data.worlds.new("Softbox")
    scene.world.use_nodes = True
    light = scene.world.node_tree.nodes["Background"].inputs
    light["Color"].default_value = (.6, .73, .8, 1)
    light["Strength"].default_value = .46
    bpy.ops.object.camera_add()
    scene.camera = bpy.context.object
    scene.camera.data.type = 'ORTHO'
    scene.camera.data.clip_start = .001
    return scene


def point(obj, target):
    obj.rotation_euler = (Vector(target)-obj.location).to_track_quat('-Z', 'Y').to_euler()


def light(location, size, energy, color, target=(0, 0, 0)):
    bpy.ops.object.light_add(type='AREA', location=location)
    fixture = bpy.context.object
    fixture.data.shape = 'DISK'
    fixture.data.size = size
    fixture.data.energy = energy
    fixture.data.color = color
    point(fixture, target)
    return fixture


def studio():
    light((-1.2, -1.6, 2.9), 2.0, 180, (1., .87, .71))
    light((1.9, 1.7, 2.1), 1.7, 235, (.77, .9, 1.))
    light((-1.8, 1., 1.05), 1.6, 90, (.64, .89, 1.))
    bpy.ops.mesh.primitive_plane_add(size=24)
    ground = bpy.context.object
    ground.data.materials.append(material("344545", .55))
    return ground


def render(path, eye, target, width):
    scene = bpy.context.scene
    scene.camera.location = eye
    scene.camera.data.ortho_scale = width
    point(scene.camera, target)
    scene.render.filepath = str(path)
    bpy.ops.render.render(write_still=True)


def place(folder, key, location, angles=(0., 0., 0.)):
    anchor = empty(key)
    load(folder / (key + '.json'), anchor)
    anchor.location = location
    anchor.rotation_euler = angles
    return anchor


def plinth(center, dimensions, color, bevel=.006):
    bpy.ops.mesh.primitive_cube_add(size=1, location=center)
    block = bpy.context.object
    block.dimensions = dimensions
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    block.data.materials.append(material(color, .45, .12))
    mod = block.modifiers.new('Edges', 'BEVEL')
    mod.width = bevel
    mod.segments = 4


def plates(folder, quick=False):
    prefix = "review-" if quick else ""

    def scene(w, h):
        setup(w//2 if quick else w, h//2 if quick else h, 3 if quick else 48)
        return studio()

    def shoot(name, eye, target, width):
        render(folder / (prefix+name+".png"), eye, target, width)

    # Scale comparison on a studio plinth with 100 mm reference ticks.
    scene(1780, 1200)
    place(folder, 'otis', (-1.05, .08, 0), (0, 0, math.pi+.45))
    plinth((.37, 0, .445), (1.99, .52, .89), "28383a", .012)
    plinth((.37, 0, .896), (2., .53, .018), "87918b", .004)
    for tick in range(21):
        plinth((-.63+tick*.1000, -.260, .863), (.004, .002, .039 if tick%5 == 0 else .018),
               'd5b260' if tick%5 == 0 else 'aab1aa', .0003)
    left = -.50
    for number, w in enumerate([.14,.20,.26,.34,.44], start=1):
        place(folder, f'oem_bp_{number:02}', (left+w*.5, 0, .905))
        left += w+.09
    shoot('scale', (.83,-4.,2.98), (0, 0, .91), 3.26)

    scene(1280, 672)
    place(folder, 'veh_battery_3', (-.273, .032, .008), (0,0,-.24))
    place(folder, 'oem_bp_05', (.305, -.04, 0), (0,0,-.24))
    shoot('comparison', (.16,-2.,1.31), (0,0,.139), 1.28)

    scene(1280, 672)
    place(folder, 'oem_bs_03', (-.137,.033,0), (0,0,-.22))
    place(folder, 'oem_bp_03', (.165,-.028,0), (0,0,-.22))
    shoot('interface', (.14,-1.,1.06), (0,0,.026), .70)

    for number, width in enumerate([.14,.20,.26,.34,.44], start=1):
        scene(780, 600)
        place(folder, f'oem_bp_{number:02}', (0,0,0))
        shoot('bp%02d'%number, (.55,-1.,1.36), (0,0,width*.114), width*1.42)
        scene(780, 600).location.z = -.3931
        place(folder, f'cart{number}', (0,0,0))
        shoot('mounted%02d'%number, (.47,-.86,.645), (0,0,-.125), 1.28)


if __name__ == '__main__':
    args = sys.argv[sys.argv.index('--')+1:]
    plates(Path(args[0]).resolve(), '--quick' in args)
