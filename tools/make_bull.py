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
# Half how wide, high and deep the round skull is, and where its middle is.
SKULL = Vector((0.312, 0.25, 0.275))
MIDDLE = Vector((0, 0.25, -0.02))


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
    part = Part("Head")
    part.dome(BONE, put(MIDDLE, scale=SKULL), 0.02, 0.32, 28, 13)
    # The muzzle: short and boxy, clearly apart from the skull.
    boxy = lambda v: math.copysign(abs(v) ** 0.62, v)
    loops = [[part.add((0, 0.11, 0.1), color(BONE, -0.2))]]
    for z, wide, high, light in ((0.1, 0.13, 0.09, -0.22), (0.2, 0.146, 0.1, -0.12), (0.28, 0.15, 0.1, -0.02), (0.325, 0.137, 0.088, 0.03), (0.344, 0.105, 0.062, 0.04)):
        loops.append([part.add((boxy(math.sin(math.tau * i / 20)) * wide, 0.105 + boxy(math.cos(math.tau * i / 20)) * high, z),
            color(BONE, light - 0.26 * smooth(0.0, -0.9, math.cos(math.tau * i / 20)))) for i in range(20)])
    loops.append([part.add((0, 0.105, 0.347), color(BONE, 0.03))])
    part.skin(loops)
    for side in (-1, 1):
        part.dome(SOCKET, put((side * 0.14, 0.28, 0.178), (-0.12, side * 0.4, 0), (0.106, 0.11, 0.06)), sides=18, rows=8, shade=0)
        part.dome(SOCKET, put((side * NOSTRIL, 0.12, 0.328), (0, side * 0.35, 0), (0.036, 0.042, 0.026)), sides=10, rows=5, shade=0)
        # Ears: a leaf, hollow and pink in front.
        ear = put((side * 0.27, 0.225, -0.01), (0, side * 0.25, side * 0.3))
        rows = [(0.0, 0.036), (0.05, 0.068), (0.12, 0.078), (0.19, 0.058), (0.238, 0.0)]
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
        return MIDDLE.y + SKULL.y * math.sqrt(max(0.0, 1 - ((z - MIDDLE.z) / SKULL.z) ** 2))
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
