"""Models the hunter: src/art/hunter.glb. Run it after changing the shape, and run Godot's --import after it:

    & "C:/Program Files/Blender Foundation/Blender 5.3/blender.exe" -b --factory-startup -P tools/make_hunter.py

The bare skull of a small mastiff on a tight hide that is tucked in under it: a big round head with a short muzzle, an
underbite and big eyes. Its stub of a tail, a bone, shows from behind which way it looks. Three parts: the body around the middle of its foot,
the head around the neck and the tail around its root.
"""
import math
import os
import sys

from mathutils import Vector

sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from blender_kit import *  # noqa: E402

HIDE = [(0.5, 0.13), (0.43, 0.185), (0.33, 0.24), (0.22, 0.288), (0.12, 0.302), (0.045, 0.28), (0.008, 0.235)]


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
    part.make()


def make_tail():
    """It wags: the game turns it about where it sits on the hide."""
    part = Part("Tail")
    part.tube([(0, -0.01, 0.02), (0, 0.03, -0.055), (0, 0.1, -0.1), (0, 0.175, -0.105)], [0.04, 0.036, 0.031, 0.03], [-0.35, -0.12, 0.0, 0.05], BONE, 9)
    for side in (-1, 1):
        part.dome(BONE, put((side * 0.034, 0.195, -0.102), scale=(0.043, 0.043, 0.04)), 0.08, 0.15, 10, 6)
    part.make()


def make_head():
    part = Part("Head")
    part.dome(BONE, put((0, 0.215, 0), scale=(0.268, 0.21, 0.222)), 0.02, 0.32, 24, 12)
    square = lambda v, much=0.6: math.copysign(abs(v) ** much, v)
    def box(rows, rgb, middle):
        loops = [[part.add((square(math.sin(math.tau * i / 18)) * wide, y, middle + square(math.cos(math.tau * i / 18)) * deep), color(rgb, light))
            for i in range(18)] for y, wide, deep, light in rows]
        part.skin([[part.add((0, rows[0][0] + 0.004, middle), color(rgb, rows[0][3]))]] + loops + [[part.add((0, rows[-1][0] - 0.004, middle), color(rgb, rows[-1][3]))]])
    # A short muzzle, and under it the jaw, that sticks out a little further.
    box([(0.198, 0.07, 0.075, 0.08), (0.18, 0.1, 0.108, 0.03), (0.13, 0.112, 0.12, -0.05), (0.095, 0.105, 0.112, -0.25)], BONE, 0.16)
    box([(0.088, 0.135, 0.12, -0.32), (0.076, 0.148, 0.134, -0.06), (0.035, 0.148, 0.134, -0.12), (0.0, 0.122, 0.11, -0.32)], BONE, 0.16)
    for side in (-1, 1):
        part.spike((0xFA, 0xF6, 0xEA), (side * 0.104, 0.07, 0.268), (side * 0.108, 0.165, 0.285), 0.03, 8, 0.05)
        part.dome(SOCKET, put((side * 0.118, 0.262, 0.158), (-0.12, side * 0.42, 0), (0.083, 0.084, 0.05)), sides=16, rows=7, shade=0)
        # Small round ears.
        part.lathe([(0.0, 0.082, -0.25), (0.05, 0.07, -0.06), (0.095, 0.045, 0.02), (0.12, 0.02, 0.08), (0.126, 0.0, 0.1)], BONE, 12, put((side * 0.17, 0.335, -0.03), (-0.1, 0, -side * 0.55)), 0.65)
    part.dome(SOCKET, put((0, 0.178, 0.272), scale=(0.046, 0.034, 0.026)), sides=12, rows=6, shade=0)
    part.make()


start()
make_body()
make_tail()
make_head()
save("hunter.glb")
