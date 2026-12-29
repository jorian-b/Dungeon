"""Models the hunter: src/art/hunter.glb. Run it after changing the shape, and run Godot's --import after it:

    & "C:/Program Files/Blender Foundation/Blender 5.3/blender.exe" -b --factory-startup -P tools/make_hunter.py

The bare skull of a small mastiff on a round red hide: a wide, low head with pointed ears and a flat muzzle, over a jaw
that is wider and sticks out further, with two fangs. Two parts: the body around the middle of its foot, and the head
with its collar around the neck.
"""
import math
import os
import sys

from mathutils import Vector

sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from blender_kit import *  # noqa: E402

HIDE = [(0.5, 0.13), (0.42, 0.18), (0.33, 0.235), (0.23, 0.28), (0.13, 0.303), (0.05, 0.29), (0.008, 0.245)]
FANG = (0xFA, 0xF6, 0xEA)


def make_body():
    part = Part("Body")
    line = []
    for r in range(11):
        high, wide = between(HIDE, r / 10)
        line.append((high, wide, -0.12 - 0.12 * smooth(0.36, 0.48, high) - 0.36 * smooth(0.3, 0.0, high)))
    part.lathe([(0.5, 0.0, -0.4)] + line + [(0.0, 0.0, -0.6)], RED, 30)
    part.make()


def make_head():
    part = Part("Head")
    # A small collar right under the skull, that goes where the head goes.
    part.lathe([(-0.045, 0.16, -0.55), (-0.045, 0.2, -0.42), (-0.01, 0.21, -0.32), (0.025, 0.2, -0.32), (0.03, 0.15, -0.5)], RED, 24, lambda p: p + Vector((0, 0, -0.02)))
    for i in range(6):
        way = math.tau * (i + 0.5) / 6
        out = Vector((math.sin(way), 0, math.cos(way)))
        part.spike(STEEL, out * 0.195 + Vector((0, -0.01, -0.02)), out * 0.265 + Vector((0, -0.01, -0.02)), 0.022)
    # Wide and heavy, and low.
    part.dome(BONE, put((0, 0.2, 0), scale=(0.262, 0.203, 0.213)), 0.02, 0.26, 24, 12)
    square = lambda v: math.copysign(abs(v) ** 0.55, v)
    def box(rows, middle):
        loops = [[part.add((square(math.sin(math.tau * i / 20)) * wide, y, middle + square(math.cos(math.tau * i / 20)) * deep), color(BONE, light))
            for i in range(20)] for y, wide, deep, light in rows]
        part.skin([[part.add((0, rows[0][0] + 0.003, middle), color(BONE, rows[0][3]))]] + loops + [[part.add((0, rows[-1][0] - 0.003, middle), color(BONE, rows[-1][3]))]])
    # A flat muzzle, and under it a jaw that is wider and sticks out further.
    box([(0.19, 0.078, 0.055, 0.04), (0.175, 0.098, 0.07, 0.0), (0.12, 0.102, 0.074, -0.06), (0.09, 0.1, 0.07, -0.2)], 0.17)
    box([(0.1, 0.132, 0.095, -0.16), (0.085, 0.15, 0.112, -0.08), (0.03, 0.15, 0.112, -0.14), (0.0, 0.128, 0.092, -0.3)], 0.13)
    for side in (-1, 1):
        part.spike(FANG, (side * 0.104, 0.08, 0.218), (side * 0.104, 0.182, 0.23), 0.029, 8, 0.05)
        part.dome(SOCKET, put((side * 0.11, 0.24, 0.168), (-0.1, side * 0.35, 0), (0.066, 0.065, 0.042)), sides=16, rows=7, shade=0)
        # Small pointed ears.
        part.spike(BONE, (side * 0.17, 0.325, -0.035), (side * 0.232, 0.44, -0.045), 0.07, 10, -0.04)
    part.dome(SOCKET, put((0, 0.172, 0.24), scale=(0.046, 0.035, 0.026)), sides=12, rows=6, shade=0)
    part.make()


start()
make_body()
make_head()
save("hunter.glb")
