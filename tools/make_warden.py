"""Models the Warden: src/art/warden.glb. Run it after changing the shape, and run Godot's --import after it:

    & "C:/Program Files/Blender Foundation/Blender 5.3/blender.exe" -b --factory-startup -P tools/make_warden.py

A skinny skeleton in armour that is far too big for it, which the gates knock off him. The bar over his nose runs on over
his helmet, like the ridge of the guard, so you see from behind which way he looks. Parts: the narrow bag he is under it, the shell and
the band that come off, the two shoulder pads, each around its own middle, and the head around the neck.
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
LINEN = (0xC2, 0xAC, 0x86)


def make_body():
    part = Part("Body")
    # A bag like the others have, but a narrow one: the shirt he wore under all that steel.
    part.lathe([(0.69, 0.0, -0.6), (0.69, 0.085, -0.6), (0.63, 0.115, -0.5), (0.55, 0.142, -0.12), (0.45, 0.16, 0.05), (0.35, 0.172, 0.05), (0.25, 0.194, 0.02),
        (0.15, 0.216, -0.06), (0.07, 0.224, -0.2), (0.02, 0.208, -0.38), (0.0, 0.17, -0.5), (0.0, 0.0, -0.5)], LINEN, 26)
    # A rope round his middle, knotted in front.
    part.lathe([(0.315, 0.172, -0.4), (0.318, 0.192, -0.1), (0.295, 0.204, 0.05), (0.272, 0.2, -0.15), (0.27, 0.18, -0.45)], LEATHER, 26)
    part.dome(LEATHER, put((0.0, 0.295, 0.2), scale=(0.036, 0.032, 0.026)), 0.12, 0.2, 10, 6)
    for x, end in ((-0.03, 0.17), (0.028, 0.2)):
        part.tube([(x * 0.3, 0.285, 0.21), (x, 0.24, 0.217), (x * 1.3, end, 0.226)], [0.013, 0.013, 0.015], [0.05, 0.05, 0.12], LEATHER, 6)
    part.make()


def rivet(part, at, way):
    part.dome(STEEL, put(at, (0, way, 0), (0.027, 0.027, 0.02)), 0.0, sides=8, rows=4)


def make_shell():
    part = Part("Shell")
    # A gorget that his neck is far too thin for: you look down into the dark. Then the shell, with a rolled edge in gold.
    part.lathe([(0.7, 0.0, -0.85), (0.7, 0.2, -0.85), (0.73, 0.245, -0.6), (0.785, 0.262, -0.1), (0.79, 0.285, 0.2), (0.76, 0.302, 0.05), (0.72, 0.298, -0.4)], PLATE, 26, squash=0.96)
    part.lathe([(0.735, 0.26, -0.35), (0.71, 0.325, 0.0), (0.65, 0.385, 0.06), (0.57, 0.428, 0.02), (0.49, 0.44, -0.1), (0.445, 0.44, -0.3)], PLATE, 30, squash=0.96)
    part.lathe([(0.47, 0.43, -0.35), (0.462, 0.455, 0.05), (0.442, 0.464, 0.1), (0.422, 0.455, -0.15), (0.415, 0.41, -0.55)], GOLD, 30, squash=0.96)
    # Where the front plate is laid over the back one.
    part.ridge([(0, 0.71, 0.315), (0, 0.65, 0.374), (0, 0.57, 0.415), (0, 0.48, 0.426)], [(0, 1, 1), (0, 0.6, 1), (0, 0.2, 1), (0, 0, 1)], lambda t: 0.022, lambda t: 0.012, PLATE, 0.06)
    for side in (-1, 1):
        for y, z in ((0.54, 0.406), (0.645, 0.36)):
            rivet(part, (side * 0.115, y, z), side * 0.3)
    part.make()


def make_pad(name):
    """A shoulder pad, as big as his whole chest."""
    part = Part(name)
    size = lambda p: Vector((p[0] * 0.82, p[1] * 1.15, p[2] * 1.14))
    part.lathe([(0.0, 0.0, -0.8), (-0.03, 0.19, -0.7), (-0.05, 0.225, -0.35), (-0.03, 0.244, -0.02), (-0.005, 0.244, 0.12), (0.012, 0.227, 0.0)], GOLD, 24, size)
    part.lathe([(0.0, 0.228, -0.25), (0.05, 0.212, -0.02), (0.105, 0.167, 0.12), (0.14, 0.1, 0.2), (0.155, 0.0, 0.24)], PLATE, 24, size)
    for i in range(6):
        way = math.tau * (i + 0.5) / 6
        rivet(part, size((math.sin(way) * 0.2, 0.068, math.cos(way) * 0.2)), way)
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
make_pad("PadLeft")
make_pad("PadRight")
make_band()
make_head()
save("warden.glb")
