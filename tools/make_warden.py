"""Models the Warden: src/art/warden.glb. Run it after changing the shape, and run Godot's --import after it:

    & "C:/Program Files/Blender Foundation/Blender 5.3/blender.exe" -b --factory-startup -P tools/make_warden.py

A lump of iron coated in plates of steel that the gates knock off him. The bar over his nose runs on over his helmet,
like the ridge of the guard, so you see from behind which way he looks. Parts: the lump, the shell and the band that
come off, and the head around the neck.
"""
import math
import os
import sys

from mathutils import Vector

sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from blender_kit import *  # noqa: E402

# Darker than the floor, or he is lost against it.
PLATE = (0x6C, 0x77, 0x93)
EMBER = (0xFF, 0x8A, 0x3C)


def lump(way):
    """How far the iron stands out from a ball, that way."""
    x, y, z = way
    return (0.05 * math.sin(5.1 * x + 2.3 * y + 1.0) + 0.045 * math.sin(4.3 * z - 3.7 * x + 2.2) + 0.04 * math.sin(6.3 * y + 3.1 * z + 0.4))


def surface(way, more=0.0):
    way = Vector(way).normalized()
    big = 1 + lump(way)
    at = Vector((way.x * 0.36 * big, 0.36 + way.y * 0.355 * big, way.z * 0.345 * big)) + way * more
    return Vector((at.x, max(at.y, 0.0), at.z))


def make_body():
    part = Part("Body")
    # The lump itself. Its faces are flat, like cast iron that was never finished.
    SIDES, ROWS = 20, 11
    loops = []
    for r in range(ROWS + 1):
        up = math.cos(math.pi * r / ROWS)
        out = math.sqrt(max(0.0, 1 - up * up))
        loop = []
        for i in range(SIDES if 0 < r < ROWS else 1):
            angle = math.tau * (i + 0.5 * (r % 2)) / SIDES
            way = Vector((math.sin(angle) * out, up, math.cos(angle) * out))
            loop.append(part.add(surface(way), color(IRON, 0.16 + 1.6 * lump(way) - 0.55 * smooth(0.1, -1.0, up))))
        loops.append(loop)
    part.skin(loops)
    # The cracks the forge inside glows through: each a jagged strip on the skin of the lump.
    for turn, high, points in ((0.35, 0.05, 5), (-0.45, -0.2, 4), (1.45, 0.1, 5), (-1.6, 0.05, 5), (2.75, 0.15, 5), (-2.6, -0.15, 4), (0.75, 0.42, 4), (2.05, 0.4, 3)):
        path, outs = [], []
        for i in range(points):
            t = i / (points - 1) - 0.5
            angle = turn + 0.35 * t + 0.11 * (i % 2 * 2 - 1)
            up = high - 0.62 * t
            flat = math.sqrt(max(0.05, 1 - up * up))
            way = Vector((math.sin(angle) * flat, up, math.cos(angle) * flat))
            path.append(surface(way, 0.004))
            outs.append(way)
        part.ridge(path, outs, lambda t: 0.007 + 0.022 * math.sin(math.pi * t), lambda t: 0.008, EMBER, 0.05)
    part.make()


def rivet(part, at, way):
    part.dome(STEEL, put(at, (0, way, 0), (0.027, 0.027, 0.02)), 0.0, sides=8, rows=4)


def make_shell():
    part = Part("Shell")
    # A gorget round the neck, and the shell with a thick rolled edge in gold.
    part.lathe([(0.74, 0.2, -0.55), (0.775, 0.235, -0.1), (0.775, 0.26, 0.2), (0.745, 0.275, 0.05), (0.715, 0.272, -0.4)], PLATE, 24, squash=0.96)
    part.lathe([(0.73, 0.235, -0.35), (0.7, 0.3, 0.0), (0.64, 0.355, 0.06), (0.56, 0.396, 0.02), (0.485, 0.41, -0.1), (0.445, 0.412, -0.3)], PLATE, 30, squash=0.96)
    part.lathe([(0.47, 0.405, -0.35), (0.462, 0.428, 0.05), (0.442, 0.436, 0.1), (0.422, 0.428, -0.15), (0.415, 0.39, -0.55)], GOLD, 30, squash=0.96)
    # Where the front plate is laid over the back one.
    part.ridge([(0, 0.7, 0.291), (0, 0.64, 0.345), (0, 0.56, 0.384), (0, 0.48, 0.397)], [(0, 1, 1), (0, 0.6, 1), (0, 0.2, 1), (0, 0, 1)], lambda t: 0.022, lambda t: 0.012, PLATE, 0.06)
    for side in (-1, 1):
        for y, z in ((0.53, 0.375), (0.635, 0.332)):
            rivet(part, (side * 0.115, y, z), side * 0.3)
        place = put((side * 0.375, 0.615, 0), (0, 0, -side * 0.45))
        size = lambda p: place((p[0] * 0.8, p[1], p[2] * 1.05))
        part.lathe([(-0.045, 0.2, -0.6), (-0.05, 0.225, -0.35), (-0.03, 0.242, -0.02), (-0.005, 0.242, 0.12), (0.012, 0.225, 0.0)], GOLD, 24, size)
        part.lathe([(0.0, 0.226, -0.25), (0.05, 0.21, -0.02), (0.105, 0.165, 0.12), (0.14, 0.1, 0.2), (0.155, 0.0, 0.24)], PLATE, 24, size)
    part.make()


def make_band():
    part = Part("Band")
    part.lathe([(0.39, 0.37, -0.55), (0.395, 0.398, 0.1), (0.375, 0.412, 0.12), (0.3, 0.417, -0.08), (0.2, 0.424, -0.16), (0.11, 0.43, -0.25), (0.09, 0.42, -0.5)], PLATE, 30)
    part.lathe([(0.1, 0.41, -0.4), (0.095, 0.44, 0.0), (0.06, 0.446, -0.02), (0.02, 0.44, -0.25), (0.0, 0.42, -0.5), (0.0, 0.36, -0.7)], GOLD, 30)
    for i in range(10):
        way = math.tau * (i + 0.5) / 10
        rivet(part, (math.sin(way) * 0.424, 0.245, math.cos(way) * 0.424), way)
    part.make()


def make_head():
    part = Part("Head")
    part.skull(top=0.32, under=-0.2, teeth=False)
    # A plain round helmet: the dome of dark iron, the rim of plate.
    part.lathe([(0.27, 0.24, -0.5), (0.264, 0.268, -0.25), (0.28, 0.285, 0.06), (0.305, 0.286, 0.2), (0.325, 0.27, 0.16), (0.325, 0.25, -0.3)], PLATE, 26, squash=0.95)
    part.lathe([(0.32, 0.252, 0.02), (0.365, 0.24, 0.12), (0.41, 0.21, 0.14), (0.45, 0.16, 0.17), (0.474, 0.09, 0.2), (0.482, 0.0, 0.2)], IRON, 26, squash=0.95)
    path, outs = [], []
    for i in range(13):
        angle = math.pi * (0.03 + 0.92 * i / 12)
        path.append((0, 0.31 + math.sin(angle) ** 0.9 * 0.17, math.cos(angle) * 0.246))
        outs.append((0, math.sin(angle), math.cos(angle) * 0.8))
    part.ridge(path, outs, lambda t: 0.03 - 0.006 * t, lambda t: 0.026, PLATE, 0.14)
    part.ridge([(0, 0.335, 0.266), (0, 0.26, 0.262), (0, 0.19, 0.25), (0, 0.13, 0.238)], [(0, 0.15, 1)] * 4, lambda t: 0.029 - 0.006 * t, lambda t: 0.014, PLATE, 0.12)
    part.make()


start()
make_body()
make_shell()
make_band()
make_head()
save("warden.glb")
