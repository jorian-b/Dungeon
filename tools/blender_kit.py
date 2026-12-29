"""What the scripts that model the characters in Blender share: make_rogue.py, make_guard.py and so on.

Everything is in the coordinates of the game: y is up, the front points along +z and a tile is 1 wide. The colours are
stored in the corners, as sRGB, with the shade that falls in folds and under things worked in.
"""
import math
import os

import bpy
from mathutils import Matrix, Vector

RED = (0xC9, 0x4A, 0x45)
BLUE = (0x3F, 0x5F, 0x96)
IRON = (0x33, 0x34, 0x3F)
GREEN = (0x3F, 0x9B, 0x74)
GOLD = (0xE0, 0xA8, 0x3C)
STEEL = (0xDF, 0xE6, 0xEE)
ARMOR = (0x8F, 0x9B, 0xB0)
WOOD = (0x8A, 0x61, 0x40)
LEATHER = (0x6F, 0x51, 0x42)
BONE = (0xEC, 0xE0, 0xC4)
SOCKET = (0x2A, 0x21, 0x38)
FACE = (0x1D, 0x18, 0x30)


def color(rgb, light=0.0, alpha=1.0):
    """Lighter for a positive number, darker for a negative one, as Godot's lightened and darkened."""
    c = [v / 255 for v in rgb]
    c = [v + (1 - v) * light for v in c] if light > 0 else [v * (1 + light) for v in c]
    return (*c, alpha)


def smooth(low, high, value):
    t = min(max((value - low) / (high - low), 0.0), 1.0)
    return t * t * (3 - 2 * t)


def between(points, t):
    """A smooth line through these points (tuples of any length), t from 0 to 1."""
    x = min(max(t, 0.0), 1.0) * (len(points) - 1)
    i = min(int(x), len(points) - 2)
    f = x - i
    a, b, c, d = (points[min(max(j, 0), len(points) - 1)] for j in (i - 1, i, i + 1, i + 2))
    return tuple(0.5 * (2 * q + (r - p) * f + (2 * p - 5 * q + 4 * r - s) * f * f + (3 * q - p - 3 * r + s) * f ** 3)
                 for p, q, r, s in zip(a, b, c, d))


def put(at=(0, 0, 0), turn=(0, 0, 0), scale=(1, 1, 1)):
    """What puts a point of a shape where it belongs: made bigger, then turned as Godot turns a node, then moved."""
    turned = Matrix.Rotation(turn[1], 3, "Y") @ Matrix.Rotation(turn[0], 3, "X") @ Matrix.Rotation(turn[2], 3, "Z")
    return lambda p: turned @ Vector((p[0] * scale[0], p[1] * scale[1], p[2] * scale[2])) + Vector(at)


class Part:
    """One mesh, put together from sheets of corners."""

    def __init__(self, name):
        self.name = name
        self.points, self.colors, self.faces, self.flat, self.weights = [], [], [], [], []

    def add(self, point, rgba, weights=None):
        self.points.append(Vector(point))
        self.colors.append(rgba)
        self.weights.append(weights or {})
        return len(self.points) - 1

    def face(self, *corners, flat=False):
        corners = [c for i, c in enumerate(corners) if c != corners[i - 1]]
        if len(corners) > 2:
            self.faces.append(corners)
            self.flat.append(flat)

    def rings(self, rings, flat=False):
        """Joins closed rings of corners, each as long as the next. A ring of one corner is a point."""
        for a, b in zip(rings, rings[1:]):
            n = max(len(a), len(b))
            for i in range(n):
                j = (i + 1) % n
                self.face(a[i % len(a)], a[j % len(a)], b[j % len(b)], b[i % len(b)], flat=flat)

    def ball(self, at, radii, shade, sides=12, rows=6, weights=None):
        """`shade` gives the colour by how high on the ball: from -1 to 1."""
        at = Vector(at)
        loops = []
        for r in range(rows + 1):
            up = -math.cos(math.pi * r / rows)
            out = math.sqrt(max(0.0, 1 - up * up))
            count = 1 if r in (0, rows) else sides
            loops.append([self.add(at + Vector((math.cos(-math.tau * i / sides) * out * radii[0], up * radii[1],
                math.sin(-math.tau * i / sides) * out * radii[2])), shade(up), weights) for i in range(count)])
        self.rings(loops)

    def skin(self, rings, flat=False):
        """As `rings`, but it finds out by itself which side is the outside: the one away from the middle of each ring."""
        def middle(ring):
            return sum((self.points[i] for i in ring), Vector()) / len(ring)
        first = len(self.faces)
        self.rings(rings, flat)
        core = sum((middle(ring) for ring in rings), Vector()) / len(rings)
        out = 0.0
        for face in self.faces[first:]:
            a, b, c = (self.points[i] for i in face[:3])
            at = sum((self.points[i] for i in face), Vector()) / len(face)
            near = min((middle(ring) for ring in rings), key=lambda m: (m - at).length)
            out += (b - a).cross(c - a).dot((at - near) + 0.3 * (at - core))
        if out < 0:
            self.faces[first:] = [face[::-1] for face in self.faces[first:]]

    def lathe(self, line, rgb, sides=24, place=lambda p: p, squash=1.0, flat=False):
        """A round shape about the y axis. `line`: how high, how wide and how light it is, from one end to the other.
        `place` puts each point where it belongs, `squash` makes it shallower along z."""
        self.skin([[self.add(place(Vector((math.sin(math.tau * i / sides) * wide, high, math.cos(math.tau * i / sides) * wide * squash))),
            color(rgb, light)) for i in range(sides if wide else 1)] for high, wide, light in line], flat)

    def dome(self, rgb, place, light=0.0, shade=0.2, sides=14, rows=7, low=-1.0):
        """A ball, or the part of it above `low`, that gets darker towards the bottom."""
        line = []
        for r in range(rows + 1):
            up = low + (1 - low) * math.sin(math.pi / 2 * (2 * r / rows - 1)) * 0.5 + (1 - low) * 0.5
            line.append((up, math.sqrt(max(0.0, 1 - up * up)) if 0 < r < rows or low > -1 else 0.0, light - shade * smooth(0.5, -1.0, up)))
        line[-1] = (1.0, 0.0, light)
        self.lathe(line, rgb, sides, place)

    def spike(self, rgb, at, to, wide, sides=6, light=0.0):
        """A point from `at` to `to`, darker at its foot."""
        at, to = Vector(at), Vector(to)
        turned = Vector((0, 1, 0)).rotation_difference((to - at).normalized())
        long = (to - at).length
        self.lathe([(0, wide, light - 0.3), (0.35 * long, wide * 0.72, light), (long, 0, light + 0.15)], rgb, sides, lambda p: turned @ Vector(p) + at)

    def tube(self, path, radii, shades, rgb, sides=8, open_ends=False):
        """A bent rod along these points, darker underneath."""
        path = [Vector(p) for p in path]
        loops = []
        across = None
        for i, at in enumerate(path):
            way = (path[min(i + 1, len(path) - 1)] - path[max(i - 1, 0)]).normalized()
            if across is None:
                across = way.cross(Vector((0, 1, 0)) if abs(way.y) < 0.9 else Vector((0, 0, 1))).normalized()
            across = (across - way * across.dot(way)).normalized()
            other = way.cross(across)
            loop = []
            for j in range(sides if radii[i] else 1):
                angle = math.tau * j / sides
                out = across * math.cos(angle) + other * math.sin(angle)
                loop.append(self.add(at + out * radii[i], color(rgb, shades[i] - 0.22 * smooth(0.1, -1.0, out.y))))
            loops.append(loop)
        if not open_ends:
            loops = [[self.add(path[0], color(rgb, shades[0]))]] + loops + [[self.add(path[-1], color(rgb, shades[-1]))]]
        self.skin(loops)

    def ridge(self, path, outs, wide, tall, rgb, light=0.0):
        """A raised strip along these points. `outs` says which way it stands up, `tall` how far, from 0 to 1 along it."""
        loops = []
        path = [Vector(p) for p in path]
        for i, at in enumerate(path):
            way = (path[min(i + 1, len(path) - 1)] - path[max(i - 1, 0)]).normalized()
            out = Vector(outs[i]).normalized()
            side = way.cross(out).normalized()
            t = i / (len(path) - 1)
            high, half = tall(t), wide(t)
            loops.append([self.add(at + side * half * x + out * h, color(rgb, light + shade))
                for x, h, shade in ((-1, -0.015, -0.25), (-0.8, high * 0.75, -0.05), (0, high, 0.12), (0.8, high * 0.75, -0.05), (1, -0.015, -0.25))])
        self.skin(loops)

    def skull(self, top=0.32, under=-0.22, place=lambda p: p, sides=20, rows=9, teeth=True, eyes=None):
        """The skull they all have, around the neck: round on top, drawn in below the cheekbones. `top` leaves out what
        is under a cap, from 0 for all of it, and `under` is the shade a cap throws. Without `teeth` it is
        the milder one: a small jaw and bigger sockets. `eyes`: how far each socket is from
        the middle, and half how wide and high it is."""
        put_ = lambda x, y, z: place(Vector((x, y, z)))
        loops = []
        for r in range(rows + 1):
            up = math.cos(math.pi * (top + (1 - top) * r / rows))
            out = math.sqrt(max(0.0, 1 - up * up))
            loop = []
            for i in range(sides if r < rows and out > 0.001 else 1):
                angle = math.tau * i / sides
                side, front = math.sin(angle), math.cos(angle)
                narrow = 1 - (0.2 if teeth else 0.08) * smooth(-0.35, -0.9, up) * max(0.0, front)
                loop.append(self.add(put_(side * out * 0.236 * narrow, 0.21 + up * 0.205, front * out * 0.222),
                    color(BONE, -0.3 * smooth(-0.1, -0.9, up) + under * smooth(0.12, 0.45, up))))
            loops.append(loop)
        self.skin(loops)
        # The jaw, a little narrower at the chin.
        loops = []
        square = lambda v: math.copysign(abs(v) ** 0.55, v)
        for y, wide, deep, light in ((0.115, 0.118, 0.1, -0.12), (0.06, 0.122, 0.104, -0.04), (0.005, 0.108, 0.094, -0.12), (-0.018, 0.085, 0.074, -0.32)):
            wide *= 1.0 if teeth else 0.88
            loops.append([self.add(put_(square(math.sin(math.tau * i / 16)) * wide, y, 0.09 + square(math.cos(math.tau * i / 16)) * deep), color(BONE, light))
                for i in range(16)])
        loops.append([self.add(put_(0, -0.022, 0.09), color(BONE, -0.35))])
        self.skin(loops)
        # Three gaps between the teeth, the sockets and the nose.
        hollow = [((x, 0.032, 0.19), (0.007, 0.03, 0.008), 6, 4) for x in (-0.05, 0.0, 0.05)] if teeth else []
        apart, wide, high = eyes or ((0.09, 0.064, 0.07) if teeth else (0.09, 0.073, 0.081))
        hollow += [((side * apart, 0.2, 0.188), (wide, high, 0.04), 14, 7) for side in (-1, 1)] + [((0, 0.115, 0.203), (0.021, 0.028, 0.014), 8, 5)]
        for at, radii, around, high in hollow:
            first = len(self.points)
            self.ball(at, radii, lambda up: color(SOCKET), around, high)
            for i in range(first, len(self.points)):
                self.points[i] = Vector(place(self.points[i]))

    def make(self, rig=None, bones=()):
        mesh = bpy.data.meshes.new(self.name)
        mesh.from_pydata([(p.x, -p.z, p.y) for p in self.points], [], self.faces)
        stored = mesh.color_attributes.new("Color", "FLOAT_COLOR", "POINT")
        for i, c in enumerate(self.colors):
            stored.data[i].color = c
        for polygon, flat in zip(mesh.polygons, self.flat):
            polygon.use_smooth = not flat
        mesh.color_attributes.active_color = stored
        mesh.validate()
        node = bpy.data.objects.new(self.name, mesh)
        bpy.context.collection.objects.link(node)
        if rig:
            groups = {bone: node.vertex_groups.new(name=bone) for bone in bones}
            for i, weights in enumerate(self.weights):
                left = 1.0 - sum(weights.values())
                for bone, weight in {**weights, "root": left}.items():
                    if weight > 0.001:
                        groups[bone].add([i], weight, "REPLACE")
            node.parent = rig
            node.modifiers.new("Armature", "ARMATURE").object = rig
        mesh.calc_loop_triangles()
        print("%s: %d triangles" % (self.name, len(mesh.loop_triangles)))


def make_rig(name, bones):
    """`bones`: name, parent, from, to."""
    rig = bpy.data.objects.new(name, bpy.data.armatures.new(name))
    bpy.context.collection.objects.link(rig)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode="EDIT")
    for bone, parent, start, end in bones:
        made = rig.data.edit_bones.new(bone)
        made.head = (start[0], -start[2], start[1])
        made.tail = (end[0], -end[2], end[1])
        if parent:
            made.parent = rig.data.edit_bones[parent]
    bpy.ops.object.mode_set(mode="OBJECT")
    return rig


def start():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def save(name):
    """Writes everything that was made to src/art/."""
    path = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "src", "art", name)
    bpy.ops.export_scene.gltf(filepath=os.path.normpath(path), export_format="GLB", export_yup=True, export_animations=False,
        export_materials="NONE", export_vertex_color="ACTIVE", export_all_vertex_colors=False, export_texcoords=False,
        export_apply=False, export_skins=True, export_def_bones=False)
