"""Models the Bone Bull: src/art/bull.glb. Run it after changing the shape, and run Godot's --import after it:

    & "C:/Program Files/Blender Foundation/Blender 5.3/blender.exe" -b --factory-startup -P tools/make_bull.py

A round red bag with a studded belt under a big round skull with horns, after pictures the user brought. A strip of hide
over the middle of the skull shows from behind which way it looks. Parts: the body, the two shoulder plates that come
off (PlateLeft is at -x), the head around the neck, and the ring around the holes of its nose.
"""
import math
import os
import sys

from mathutils import Vector

sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from blender_kit import *  # noqa: E402

HIDE = (0x9C, 0x3F, 0x45)
HORN = (0x8B, 0x8B, 0x93)
PINK = (0xE8, 0xB0, 0xA8)
BELT_AT = 0.3
NOSTRIL = 0.085
RING = 0.1
SKULL = [(-0.29, 0.25, 0.0, 0.0), (-0.272, 0.25, 0.13, 0.11), (-0.2, 0.252, 0.235, 0.2), (-0.09, 0.254, 0.3, 0.244), (0.02, 0.25, 0.308, 0.244), (0.11, 0.235, 0.278, 0.218),
         (0.18, 0.2, 0.215, 0.178), (0.24, 0.158, 0.172, 0.138), (0.3, 0.125, 0.156, 0.108), (0.335, 0.115, 0.13, 0.084), (0.35, 0.11, 0.075, 0.048), (0.355, 0.11, 0.0, 0.0)]


def make_body():
    part = Part("Body")
    line = []
    ROWS = 13
    for r in range(ROWS + 1):
        up = math.cos(math.pi * r / ROWS)
        y = 0.31 + up * 0.31
        line.append((max(y, 0.0), 0.385 * math.sqrt(max(0.0, 1 - up * up)) ** 0.85, -0.4 * smooth(0.42, 0.56, y) - 0.45 * smooth(0.24, 0.0, y)))
    part.lathe(line, HIDE, 32)
    part.lathe([(BELT_AT - 0.05, 0.37, -0.5), (BELT_AT - 0.045, 0.398, -0.22), (BELT_AT - 0.02, 0.41, 0.0), (BELT_AT + 0.02, 0.41, 0.08), (BELT_AT + 0.045, 0.397, 0.2),
        (BELT_AT + 0.05, 0.37, -0.3)], GOLD, 32)
    for i in range(12):
        way = math.tau * (i + 0.5) / 12
        part.dome(GOLD, put((math.sin(way) * 0.41, BELT_AT, math.cos(way) * 0.41), (0, way, 0), (0.026, 0.026, 0.02)), 0.35, sides=8, rows=4)
    # The buckle.
    square = lambda v: math.copysign(abs(v) ** 0.4, v)
    loops = []
    for z, big, light in ((0.39, 1.0, -0.4), (0.425, 1.0, 0.1), (0.436, 0.86, 0.3), (0.43, 0.6, -0.25)):
        loops.append([part.add((square(math.sin(math.tau * i / 16)) * 0.082 * big, BELT_AT + square(math.cos(math.tau * i / 16)) * 0.062 * big, z), color(GOLD, light)) for i in range(16)])
    loops.append([part.add((0, BELT_AT, 0.43), color(GOLD, -0.25))])
    part.skin(loops)
    part.make()


def make_plate(name, side):
    """A plate over the shoulder: grey iron with a gold rim and a spike."""
    part = Part(name)
    place = put((side * 0.335, 0.555, -0.02), (0, 0, -side * 0.5))
    size = lambda p: place((p[0] * 0.93, p[1], p[2] * 1.02))
    part.lathe([(-0.045, 0.17, -0.6), (-0.05, 0.212, -0.35), (-0.03, 0.232, -0.05), (0.0, 0.232, 0.15), (0.02, 0.214, 0.1), (0.02, 0.2, -0.3)], GOLD, 22, size)
    part.lathe([(0.015, 0.21, -0.3), (0.05, 0.198, -0.1), (0.1, 0.16, 0.02), (0.135, 0.1, 0.1), (0.15, 0.0, 0.14)], ARMOR, 22, size)
    part.lathe([(0.12, 0.078, -0.35), (0.15, 0.072, 0.0), (0.16, 0.05, 0.1)], GOLD, 10, place)
    part.spike(STEEL, place((side * 0.01, 0.14, 0)), place((side * 0.05, 0.32, 0)), 0.055, 8, -0.1)
    part.make()


def make_head():
    SIDES, ROWS = 26, 20
    part = Part("Head")
    loops = []
    for r in range(ROWS + 1):
        z, y, wide, high = between(SKULL, r / ROWS)
        ends = r in (0, ROWS)
        loop = []
        for i in range(1 if ends else SIDES):
            angle = math.tau * i / SIDES
            s, c = math.sin(angle), math.cos(angle)
            # The muzzle is boxier than the skull.
            boxy = 1 - 0.28 * smooth(0.14, 0.26, z)
            s, c = math.copysign(abs(s) ** boxy, s), math.copysign(abs(c) ** boxy, c)
            light = 0.02 - 0.32 * smooth(0.05, -0.9, c) - 0.08 * smooth(0.13, 0.2, z) * smooth(0.27, 0.2, z) - 0.03 * smooth(0.2, 0.3, z)
            loop.append(part.add((0 if ends else s * wide, y + (0 if ends else c * high), z), color(BONE, light)))
        loops.append(loop)
    part.skin(loops)
    for side in (-1, 1):
        part.dome(SOCKET, put((side * 0.142, 0.272, 0.158), (-0.25, side * 0.42, 0), (0.108, 0.11, 0.074)), sides=18, rows=8, shade=0)
        part.dome(SOCKET, put((side * NOSTRIL, 0.12, 0.328), (0, side * 0.35, 0), (0.036, 0.042, 0.026)), sides=10, rows=5, shade=0)
        # Ears: a leaf, hollow and pink in front.
        ear = put((side * 0.27, 0.225, -0.01), (0, side * 0.25, side * 0.3))
        rows = [(0.0, 0.03), (0.05, 0.056), (0.11, 0.062), (0.17, 0.046), (0.215, 0.0)]
        loops = []
        for x, high in rows:
            loops.append([part.add(ear((side * x, h * high, z)), rgba) for h, z, rgba in (
                (-1, 0.0, color(BONE, -0.2)), (-0.6, 0.026, color(BONE, -0.05)), (-0.45, 0.012, color(PINK, -0.12)), (0.45, 0.012, color(PINK, 0.0)), (0.6, 0.026, color(BONE, 0.05)),
                (1, 0.0, color(BONE, 0.0)), (0, -0.03, color(BONE, -0.15)))[:7 if high else 1]])
        part.skin(loops)
        # A horn: one bent rod that sweeps out and up, with a cuff at its foot and a point of gold.
        path, radii = [], []
        for i in range(10):
            t = i / 9
            path.append((side * (0.2 + 0.24 * math.sin(t * 2.0)), 0.36 + 0.36 * t ** 1.5, -0.04 + 0.05 * t))
            radii.append(0.092 + (0.036 - 0.092) * t)
        part.tube(path[:8], radii[:8], [-0.25 + 0.35 * i / 7 for i in range(8)], HORN, 12)
        end = Vector(path[-1]) + (Vector(path[-1]) - Vector(path[-2])) * 0.9
        part.tube([path[6], path[7], path[8], path[9], end], [radii[6] + 0.007, radii[7] + 0.007, radii[8] + 0.003, radii[9] * 0.8, 0.0], [-0.1, 0.0, 0.08, 0.15, 0.25], GOLD, 12)
    # The strip of hide, from its brow to the back of its head.
    def top_of(z):
        t = next(i / 300 for i in range(301) if between(SKULL, i / 300)[0] >= z)
        _, y, _, high = between(SKULL, t)
        return y + high
    zs = [0.13, 0.08, 0.02, -0.05, -0.12, -0.18, -0.23, -0.262]
    part.ridge([(0, top_of(z) - 0.004, z) for z in zs], [(0, 1, 0.5), (0, 1, 0.3), (0, 1, 0.1), (0, 1, 0), (0, 1, -0.3), (0, 1, -0.6), (0, 1, -1), (0, 0.6, -1)],
        lambda t: 0.018 + 0.03 * math.sin(math.pi * (0.08 + 0.7 * t)), lambda t: 0.026 * math.sin(math.pi * (0.08 + 0.84 * t)) + 0.004, HIDE, 0.0)
    part.make()


def make_nose_ring():
    """In at one hole, round under the muzzle and out at the other."""
    part = Part("Ring")
    start_ = math.asin(NOSTRIL / RING)
    path = []
    for i in range(17):
        turn = -start_ + (start_ * 2 - math.tau) * i / 16
        path.append((RING * math.sin(turn), RING * (math.cos(turn) - math.cos(start_)), -0.03 if i in (0, 16) else 0.016))
    part.tube(path, [0.017] * 17, [0.1] * 17, GOLD, 8)
    part.make()


start()
make_body()
make_plate("PlateLeft", -1)
make_plate("PlateRight", 1)
make_head()
make_nose_ring()
save("bull.glb")
