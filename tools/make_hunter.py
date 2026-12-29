"""Models the hunter: src/art/hunter.glb. Run it after changing the shape, and run Godot's --import after it:

    & "C:/Program Files/Blender Foundation/Blender 5.3/blender.exe" -b --factory-startup -P tools/make_hunter.py

The bare skull of a mastiff on a tight hide that is tucked in under it. A row of spikes runs from its brow down its
back, so you see from behind which way it looks. Two parts: the body around the middle of its foot and the head around
the neck.
"""
import math
import os
import sys

from mathutils import Vector

sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from blender_kit import *  # noqa: E402

HIDE = [(0.5, 0.13), (0.43, 0.185), (0.33, 0.24), (0.22, 0.288), (0.12, 0.302), (0.045, 0.28), (0.008, 0.235)]
# From the back of the skull to the end of its nose: how far to the front, how high, and half how wide and high it is.
SKULL = [(-0.205, 0.2, 0.0, 0.0), (-0.19, 0.2, 0.1, 0.09), (-0.13, 0.21, 0.195, 0.165), (-0.03, 0.215, 0.25, 0.195), (0.06, 0.21, 0.262, 0.185),
         (0.13, 0.198, 0.22, 0.15), (0.185, 0.175, 0.15, 0.1), (0.25, 0.158, 0.118, 0.076), (0.31, 0.152, 0.104, 0.064), (0.335, 0.148, 0.08, 0.045), (0.345, 0.146, 0.0, 0.0)]


def make_body():
    SIDES, ROWS = 30, 9
    part = Part("Body")
    loops = []
    for r in range(ROWS + 1):
        high, wide = between(HIDE, r / ROWS)
        loop = []
        for i in range(SIDES):
            angle = math.tau * i / SIDES
            # Haunches: it bulges out at the sides, a little to the back.
            out = 0.022 * smooth(0.4, 0.15, high) * max(0.0, math.cos(2 * (abs((angle + math.pi) % math.tau - math.pi) - 1.9)))
            loop.append(part.add((math.sin(angle) * (wide + out), high, math.cos(angle) * (wide + out)),
                color(RED, -0.5 * smooth(0.34, 0.46, high) - 0.42 * smooth(0.2, 0.0, high) + 3.0 * out)))
        loops.append(loop)
    loops.append([part.add((0, 0, 0), color(RED, -0.6))])
    part.skin(loops)
    # The collar.
    part.lathe([(0.41, 0.17, -0.5), (0.415, 0.207, -0.35), (0.445, 0.216, -0.2), (0.475, 0.205, -0.25), (0.48, 0.16, -0.5)], LEATHER, 22)
    for i in range(7):
        way = math.tau * i / 7 + math.tau / 14 * 0
        if i == 0:
            continue
        out = Vector((math.sin(way), 0.0, math.cos(way)))
        part.spike(STEEL, out * 0.2 + Vector((0, 0.445, 0)), out * 0.292 + Vector((0, 0.44, 0)), 0.026)
    # The spikes go on down its back.
    for y, long in ((0.35, 0.085), (0.245, 0.075), (0.145, 0.06)):
        t = next(i / 60 for i in range(61) if between(HIDE, i / 60)[0] <= y)
        wide = between(HIDE, t)[1]
        part.spike(STEEL, (0, y, -wide + 0.012), (0, y + long * 0.75, -wide - long * 0.6), 0.034, 6)
    part.make()


def top_of(z):
    t = next(i / 200 for i in range(201) if between(SKULL, i / 200)[0] >= z)
    _, y, _, high = between(SKULL, t)
    return y + high


def make_head():
    SIDES = 22
    part = Part("Head")
    loops = []
    ROWS = 18
    for r in range(ROWS + 1):
        z, y, wide, high = between(SKULL, r / ROWS)
        ends = r in (0, ROWS)
        loop = []
        for i in range(1 if ends else SIDES):
            angle = math.tau * i / SIDES
            s, c = math.sin(angle), math.cos(angle)
            # Flat underneath, with cheekbones.
            low = 0.72 if c < 0 else 1.0
            light = 0.02 - 0.34 * smooth(0.0, -0.9, c) - 0.1 * smooth(0.16, 0.24, z) * smooth(0.27, 0.2, z)
            loop.append(part.add((s * max(wide, 0.0) if not ends else 0.0, y + (c * max(high, 0.0) * low if not ends else 0.0), z), color(BONE, light)))
        loops.append(loop)
    part.skin(loops)
    # The jaw sticks out under the nose, with the fangs pointing up from it.
    square = lambda v: math.copysign(abs(v) ** 0.6, v)
    loops = []
    for y, wide, deep, light in ((0.09, 0.128, 0.19, -0.3), (0.075, 0.142, 0.206, -0.1), (0.035, 0.14, 0.204, -0.14), (0.0, 0.118, 0.182, -0.3)):
        loops.append([part.add((square(math.sin(math.tau * i / 18)) * wide, y, 0.17 + square(math.cos(math.tau * i / 18)) * deep), color(BONE, light)) for i in range(18)])
    loops = [[part.add((0, 0.085, 0.17), color(SOCKET, 0.0))]] + loops + [[part.add((0, -0.006, 0.16), color(BONE, -0.4))]]
    part.skin(loops)
    for side in (-1, 1):
        part.spike((0xFA, 0xF6, 0xEA), (side * 0.098, 0.07, 0.325), (side * 0.108, 0.2, 0.348), 0.031, 7, 0.0)
        part.dome(SOCKET, put((side * 0.118, 0.247, 0.142), (0.15, side * 0.42, side * -0.25), (0.072, 0.066, 0.05)), sides=14, rows=7, shade=0)
        # Small ears, cut from the bone like the rest.
        part.spike(BONE, (side * 0.17, 0.32, -0.03), (side * 0.225, 0.45, -0.17), 0.066, 8, -0.08)
    part.dome(SOCKET, put((0, 0.178, 0.325), scale=(0.046, 0.034, 0.028)), sides=10, rows=5, shade=0)
    # The crest of the skull, from between its eyes to the back, and the first of the spikes on it.
    zs = [0.095, 0.06, 0.015, -0.035, -0.09, -0.14, -0.175]
    part.ridge([(0, top_of(z) - 0.004, z) for z in zs], [(0, 1, 0.25), (0, 1, 0.15), (0, 1, 0.05), (0, 1, 0), (0, 1, -0.3), (0, 1, -0.8), (0, 0.6, -1)],
        lambda t: 0.012 + 0.03 * math.sin(math.pi * min(1, t * 0.9 + 0.1)), lambda t: 0.018 * math.sin(math.pi * (0.1 + 0.8 * t)), RED, -0.3)
    for z, tall, back in ((0.05, 0.075, 0.03), (-0.045, 0.09, 0.05), (-0.135, 0.085, 0.075)):
        y = top_of(z)
        part.spike(STEEL, (0, y - 0.01, z), (0, y + tall, z - back), 0.03, 6)
    part.make()


start()
make_body()
make_head()
save("hunter.glb")
