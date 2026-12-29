"""Models the Bell Ringer: src/art/ringer.glb. Run it after changing the shape, and run Godot's --import after it:

    & "C:/Program Files/Blender Foundation/Blender 5.3/blender.exe" -b --factory-startup -P tools/make_ringer.py

A small hooded hunchback, bent far forward under a great bell on his back, after a picture the user brought. The numbers
in capitals are where the game expects things. Parts: the body with the posts and the lantern, the head around the neck,
the bell around the pin it hangs on, and the two pieces that break out of its lip.
"""
import math
import os
import sys

from mathutils import Vector

sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from blender_kit import *  # noqa: E402

ROBE = (0x7A, 0x42, 0x5C)
DARK = (0x4A, 0x46, 0x58)
BRONZE = (0xC7, 0x9A, 0x45)
GLOW = (0xFF, 0xC6, 0x3D)
SIZE = 0.56
# Wider apart than the mouth of the bell, so that it swings between them.
POST = 0.4
HOLD = Vector((0, 0.98, -0.295))
HELD = 0.38
LEAN = 0.2
FORWARD = 0.345
UP = HELD * SIZE


def make_body():
    part = Part("Body")
    # An egg that leans forward.
    egg = put((0, 0.3, 0.03), (0.3, 0, 0), (0.33, 0.31, 0.32))
    def floor(p):
        p = egg(p)
        return Vector((p.x, max(p.y, 0.0), p.z))
    part.lathe([(math.cos(math.pi * r / 11), math.sin(math.pi * r / 11), -0.5 * smooth(4.5, 11, r)) for r in range(12)], ROBE, 28, floor)
    # The cape, with a gold hem that dips a little between its folds.
    SIDES = 32
    loops = []
    for y, wide, light in ((0.5, 0.2, -0.5), (0.46, 0.255, -0.12), (0.41, 0.31, 0.06), (0.36, 0.352, 0.12), (0.335, 0.366, 0.04)):
        loops.append([part.add((math.sin(math.tau * i / SIDES) * (wide + 0.008 * math.cos(8 * math.tau * i / SIDES)), y, 0.02 + math.cos(math.tau * i / SIDES) * (wide + 0.008 * math.cos(8 * math.tau * i / SIDES))),
            color(ROBE, light)) for i in range(SIDES)])
    part.skin(loops)
    part.lathe([(0.345, 0.355, 0.0), (0.342, 0.378, 0.12), (0.325, 0.383, 0.02), (0.308, 0.376, -0.2), (0.31, 0.33, -0.5)], GOLD, 32, lambda p: p + Vector((0, 0, 0.02)))
    # The seam down his front.
    part.ridge([(0, 0.3, 0.352), (0, 0.24, 0.366), (0, 0.16, 0.362), (0, 0.09, 0.335), (0, 0.04, 0.29)], [(0, 0.2, 1), (0, 0, 1), (0, -0.1, 1), (0, -0.4, 1), (0, -0.7, 1)],
        lambda t: 0.02, lambda t: 0.012, GOLD, -0.05)
    at = lambda up: HOLD + Vector((0, up, -up * LEAN))
    for side in (-1, 1):
        out = Vector((side * POST, 0, 0))
        # The strap over his shoulder, with its buckle.
        part.ridge([(side * 0.2, 0.49, 0.13), (side * 0.215, 0.45, 0.235), (side * 0.215, 0.4, 0.305), (side * 0.205, 0.35, 0.335)],
            [(side * 0.3, 1, 0.6), (side * 0.3, 0.9, 0.8), (side * 0.3, 0.5, 1), (side * 0.3, 0.4, 1)], lambda t: 0.034, lambda t: 0.018, LEATHER, 0.05)
        part.dome(GOLD, put((side * 0.212, 0.375, 0.337), (-0.5, side * 0.45, 0), (0.05, 0.042, 0.024)), 0.12, sides=4, rows=3)
        # The post, with bands where it holds the bell and where the strut comes in, and a gold point.
        part.tube([at(-0.68) + out, at(-0.3) + out, at(0) + out, at(0.5) + out], [0.046, 0.045, 0.043, 0.04], [-0.3, -0.12, 0.0, 0.1], WOOD, 8)
        place = lambda up: put(at(up) + out, (-math.atan(LEAN), 0, 0))
        for up, wide, tall in ((0.0, 0.066, 0.05), (-0.2, 0.058, 0.034)):
            part.lathe([(-tall, 0.04, -0.4), (-tall, wide, -0.2), (0, wide + 0.006, 0.05), (tall, wide, 0.15), (tall, 0.04, -0.2)], GOLD, 10, place(up))
        part.lathe([(-0.03, 0.04, -0.3), (-0.02, 0.066, -0.15), (0.015, 0.07, 0.1), (0.05, 0.052, 0.1), (0.13, 0.0, 0.25)], GOLD, 10, place(0.5))
        part.tube([at(-0.2) + out, Vector((side * 0.24, 0.5, -0.02))], [0.035, 0.035], [-0.2, -0.05], WOOD, 7)
    # The bar across his back that the posts stand in.
    feet = at(-0.64)
    part.tube([feet + Vector((-POST - 0.07, 0, 0)), feet + Vector((POST + 0.07, 0, 0))], [0.052, 0.052], [-0.15, -0.15], WOOD, 8)
    # The lantern on its curled hook, beside his head.
    hook = at(0.42) + Vector((POST, 0, 0))
    curl = [hook + Vector(p) for p in ((0, 0, 0), (0.03, 0.09, 0.07), (0.07, 0.145, 0.2), (0.115, 0.135, 0.36), (0.14, 0.07, 0.465), (0.14, 0.0, 0.48))]
    part.tube(curl, [0.024, 0.024, 0.022, 0.02, 0.016, 0.012], [-0.1, 0.0, 0.15, 0.15, 0.1, 0.0], DARK, 7)
    lamp = hook + Vector((0.14, -0.15, 0.48))
    part.lathe([(0.15, 0.0, 0.0), (0.145, 0.022, 0.0), (0.125, 0.022, -0.1), (0.12, 0.04, 0.1), (0.095, 0.066, 0.12), (0.085, 0.064, -0.2), (0.085, 0.05, -0.4)], GOLD, 12, put(lamp))
    part.lathe([(0.09, 0.05, 0.3), (0.06, 0.082, 0.42), (-0.03, 0.09, 0.42), (-0.07, 0.066, 0.2)], GLOW, 12, put(lamp))
    part.lathe([(-0.062, 0.06, -0.2), (-0.066, 0.09, 0.05), (-0.085, 0.09, -0.1), (-0.11, 0.05, -0.3), (-0.115, 0.0, -0.3)], GOLD, 12, put(lamp))
    part.make()


def make_head():
    part = Part("Head")
    front = Vector((0, 0, FORWARD))
    # The hood throws a shadow over his forehead. The back of the skull is flat: the bell needs the room.
    part.skull(top=0.0, under=-0.34, place=lambda p: Vector((p[0] * 1.16, p[1] * 1.14 - 0.005, p[2] * (1.12 if p[2] > 0 else 0.72) + 0.03)) + front, teeth=False)
    # The hood, from inside the rim round his face to its pointed top. How far to the front, how high, half how wide and
    # high it is, and how light. Its edge comes furthest forward over his brow.
    rings = [(0.1, 0.25, 0.262, 0.235, -0.75), (0.15, 0.25, 0.268, 0.245, -0.5), (0.185, 0.25, 0.285, 0.264, 0.05), (0.18, 0.25, 0.312, 0.292, 0.3), (0.14, 0.25, 0.328, 0.306, 0.16),
             (0.1, 0.25, 0.318, 0.298, -0.12), (0.02, 0.255, 0.322, 0.3, 0.0), (-0.06, 0.275, 0.3, 0.285, 0.0), (-0.12, 0.32, 0.24, 0.232, 0.02), (-0.16, 0.385, 0.165, 0.165, 0.05),
             (-0.185, 0.455, 0.09, 0.095, 0.08), (-0.2, 0.515, 0.03, 0.035, 0.12)]
    SIDES = 26
    loops = []
    for n, (z, y, wide, high, light) in enumerate(rings):
        loop = []
        for i in range(SIDES):
            angle = math.tau * i / SIDES
            s, c = math.sin(angle), math.cos(angle)
            over = (0.035 * max(0.0, c) ** 1.5 - 0.02 * max(0.0, -c)) if n < 6 else 0.0
            shade = light - 0.32 * smooth(0.0, -0.95, c)
            loop.append(part.add(front + Vector((s * wide, y + c * high, z + over)), color(ROBE, max(shade - 0.08, -0.8))))
        loops.append(loop)
    loops.append([part.add(front + Vector((0, 0.56, -0.208)), color(ROBE, 0.1))])
    part.skin(loops)
    part.make()


def lip(part, quarter):
    """A quarter of the thick lip round the mouth of the bell: 0 is in front. It ends in knobs, so what is left where
    one is gone looks broken off cleanly."""
    path = []
    for step in range(9):
        way = math.tau * (quarter / 4 + (step - 4) / 32 * 0.98)
        path.append((math.sin(way) * 0.565 * SIZE, UP - 0.87 * SIZE, math.cos(way) * 0.565 * SIZE))
    part.tube(path, [0.062 * SIZE] * 9, [0.2] * 9, BRONZE, 8)
    for end in (path[0], path[-1]):
        part.dome(BRONZE, put(end, scale=(0.064 * SIZE,) * 3), 0.2, sides=8, rows=5)


def make_bell():
    part = Part("Bell")
    # In clear steps, each with a light edge on top: the crown, the band and the mouth.
    part.lathe([(UP + y * SIZE, w * SIZE, light) for y, w, light in (
        (0.0, 0.0, 0.2), (-0.02, 0.13, 0.18), (-0.07, 0.215, 0.1), (-0.15, 0.275, -0.02), (-0.235, 0.3, -0.25),
        (-0.24, 0.325, 0.3), (-0.265, 0.345, 0.25), (-0.33, 0.352, 0.12), (-0.355, 0.335, -0.15), (-0.36, 0.325, -0.32),
        (-0.45, 0.35, -0.05), (-0.57, 0.39, 0.0), (-0.67, 0.44, -0.08), (-0.705, 0.462, -0.3), (-0.71, 0.485, 0.28), (-0.745, 0.505, 0.18), (-0.79, 0.53, 0.04),
        (-0.87, 0.55, -0.12), (-0.9, 0.52, -0.4), (-0.84, 0.47, -0.65), (-0.6, 0.34, -0.8), (-0.5, 0.0, -0.8))], BRONZE, 30)
    for i in range(10):
        way = math.tau * i / 10
        part.dome(BRONZE, put((math.sin(way) * 0.352 * SIZE, UP - 0.297 * SIZE, math.cos(way) * 0.352 * SIZE), scale=(0.03 * SIZE,) * 3), 0.42, sides=7, rows=4)
    part.tube([(0, UP + (0.05 + math.cos(math.tau * i / 10) * 0.075) * SIZE, math.sin(math.tau * i / 10) * 0.075 * SIZE) for i in range(11)],
        [0.03 * SIZE] * 11, [0.1] * 11, BRONZE, 7)
    part.dome(BRONZE, put((0, UP - 0.95 * SIZE, 0), scale=(0.13 * SIZE,) * 3), -0.25, sides=12, rows=6)
    # The pin that rests on the posts.
    part.tube([(-POST, 0, 0), (POST, 0, 0)], [0.028, 0.028], [0.0, 0.0], DARK, 7)
    lip(part, 0)
    lip(part, 2)
    part.make()
    for name, quarter in (("LipLeft", 1), ("LipRight", 3)):
        piece = Part(name)
        lip(piece, quarter)
        piece.make()


start()
make_body()
make_head()
make_bell()
save("ringer.glb")
