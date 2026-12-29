"""Models the patrol: src/art/patrol.glb. Run it after changing the shape, and run Godot's --import after it:

    & "C:/Program Files/Blender Foundation/Blender 5.3/blender.exe" -b --factory-startup -P tools/make_patrol.py

A watchman in a long, heavy coat that flares out to the floor. Its stand-up collar is open in front and has a gold clasp
at the back, so you see from behind which way he goes. Three parts: the body, with the pike, around the middle of the
hem, the head with the candle around the neck, and the flame around the wick.
"""
import math
import os
import sys

from mathutils import Vector

sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from blender_kit import *  # noqa: E402

WAX = (0xF2, 0xD6, 0x9A)
# Where the wax ran down his skull, and how far: from the front, on towards his left hand.
DRIPS = ((0.95, 0.18), (-0.95, 0.46), (1.9, 0.44), (2.9, 0.16), (4.0, 0.34))
HAND = Vector((0.27, 0.38, 0.1))
PIKE = 1.25
PIKE_TILT = 0.16
# How high and how wide the coat is, from the neck down.
COAT = [(0.5, 0.13), (0.43, 0.165), (0.34, 0.187), (0.24, 0.217), (0.14, 0.257), (0.05, 0.3), (0.012, 0.308)]


def coat_width(angle, t):
    """Two wide folds on each side, and the slit at the back that opens towards the hem."""
    out = 0.013 * smooth(0.3, 1.0, t) * math.cos(4 * angle)
    behind = abs((angle % math.tau) - math.pi)
    return out - 0.03 * smooth(0.35, 1.0, t) * smooth(0.16, 0.0, behind)


def make_body():
    SIDES, ROWS = 36, 9
    part = Part("Body")
    loops = []
    for r in range(ROWS + 1):
        t = r / ROWS
        high, wide = between(COAT, t)
        loop = []
        for i in range(SIDES):
            angle = math.tau * i / SIDES
            out = coat_width(angle, t)
            light = -0.45 * smooth(0.36, 0.46, high) - 0.3 * smooth(0.3, 0.0, high) + 3.0 * min(out, 0.0) * 6 * 0.5 + 2.5 * max(out, 0.0)
            loop.append(part.add((math.sin(angle) * (wide + out), high, math.cos(angle) * (wide + out)), color(BLUE, max(light, -0.7))))
        loops.append(loop)
    for scale, y, light in ((0.95, 0.0, -0.7), (0.0, 0.0, -0.7)):
        loops.append([part.add((math.sin(math.tau * i / SIDES) * 0.3 * scale, y, math.cos(math.tau * i / SIDES) * 0.3 * scale), color(BLUE, light))
            for i in range(SIDES if scale else 1)])
    part.skin(loops)
    # Where the coat closes in front: the edge of the upper half, with a row of buttons on both sides.
    path, outs = [], []
    for i in range(7):
        y, wide = between(COAT, 0.12 + 0.86 * i / 6)
        path.append((0, y, wide + 0.012 * smooth(0.3, 1.0, 0.12 + 0.86 * i / 6)))
        outs.append((0, 0.4, 1))
    part.ridge(path, outs, lambda t: 0.012, lambda t: 0.004, BLUE, -0.55)
    for y in (0.335, 0.24, 0.145):
        t = next(i / 60 for i in range(61) if between(COAT, i / 60)[0] <= y)
        wide = between(COAT, t)[1] + 0.01
        for side in (-1, 1):
            angle = side * 0.055 / wide
            part.dome(GOLD, put((math.sin(angle) * wide, y, math.cos(angle) * wide), scale=(0.02, 0.02, 0.014)), 0.12, sides=8, rows=4)
    # The half belt at the back, with a buckle over the slit.
    path, outs = [], []
    for i in range(9):
        angle = math.pi + 1.0 * (i / 4 - 1)
        wide = between(COAT, 0.44)[1] + 0.012
        path.append((math.sin(angle) * wide, 0.265, math.cos(angle) * wide))
        outs.append((math.sin(angle), 0.3, math.cos(angle)))
    part.ridge(path, outs, lambda t: 0.024, lambda t: 0.012, GOLD, -0.05)

    # The collar: it stands up behind his head and comes down to two points in front.
    LONG = 24
    loops = []
    for i in range(LONG + 1):
        t = i / LONG * 2 - 1
        angle = math.pi + t * 2.62
        back = 1 - abs(t) ** 2.4
        low, high = 0.4, 0.47 + 0.165 * back
        foot, top = 0.165, 0.2 + 0.115 * back + 0.02 * (1 - back)
        way = Vector((math.sin(angle), 0, math.cos(angle)))
        loops.append([part.add(way * w + Vector((0, y, 0)), color(BLUE, light)) for w, y, light in (
            (foot, low, -0.5), (foot + (top - foot) * 0.55, low + (high - low) * 0.5, -0.12), (top + 0.012, high - 0.012, 0.1), (top + 0.004, high + 0.006, 0.36),
            (top - 0.02, high - 0.004, 0.16), (foot + (top - foot) * 0.5 - 0.03, low + (high - low) * 0.5, -0.45), (foot - 0.03, low, -0.6))])
    part.skin(loops)
    # The clasp that holds it at the back.
    part.ridge([(0, 0.615, -0.314), (0, 0.565, -0.29), (0, 0.51, -0.25), (0, 0.45, -0.2)], [(0, 0.35, -1)] * 4, lambda t: 0.03 - 0.008 * t, lambda t: 0.016, GOLD, 0.02)

    # The pike, in his right hand: its butt by the foot, its point high above his head and a little ahead.
    along = Vector((0, math.cos(PIKE_TILT), math.sin(PIKE_TILT)))
    butt = HAND - along * 0.32
    turned = lambda up: put(butt + along * up, (PIKE_TILT, 0, 0))
    part.lathe([(0, 0, -0.3), (0, 0.022, -0.3), (PIKE, 0.022, 0.0)], WOOD, 8, turned(0))
    part.ball(HAND, (0.062, 0.058, 0.06), lambda up: color(BONE, -0.12 + 0.1 * up), 12, 7)
    part.lathe([(-0.02, 0.0, -0.2), (-0.015, 0.036, -0.2), (0.02, 0.04, 0.1), (0.045, 0.024, 0.0), (0.05, 0.0, 0.0)], GOLD, 10, turned(PIKE))
    # A leaf with a ridge on both its flat sides, each face with its own corners.
    leaf = [(0.03, 0.02), (0.1, 0.055), (0.17, 0.045), (0.33, 0.0)]
    place = turned(PIKE)
    for side in (1, -1):
        for edge in (1, -1):
            shade = 0.06 if edge > 0 else -0.14
            rows = [(part.add(place((0, y, side * 0.02 * min(1, w / 0.03))), color(STEEL, shade)), part.add(place((edge * w, y, 0)), color(STEEL, shade))) for y, w in leaf]
            for (a, b), (c, d) in zip(rows, rows[1:]):
                part.face(*((a, b, d, c) if edge * side > 0 else (a, c, d, b)), flat=True)
    part.make()


def make_head():
    part = Part("Head")
    part.skull(top=0.0, under=-0.05, teeth=False, eyes=(0.078, 0.058, 0.07))
    # The wax that ran out over his skull, in one skin with an uneven edge.
    SIDES = 40
    loops = []
    for up, light in ((0.0, 0.1), (0.35, 0.1), (0.65, 0.12), (0.88, 0.2), (1.0, 0.0), (1.0, -0.4)):
        loop = []
        for i in range(SIDES if up else 1):
            angle = math.tau * i / SIDES
            run = 0.54 + sum(long * math.exp(-(math.remainder(angle - way, math.tau) / 0.24) ** 2) for way, long in DRIPS)
            tilt = up * run * 1.25
            thick = 1.08 if light > 0.05 else 1.06 if light > -0.2 else 0.98
            loop.append(part.add((math.sin(tilt) * math.sin(angle) * 0.236 * thick, 0.21 + math.cos(tilt) * 0.205 * thick, math.sin(tilt) * math.cos(angle) * 0.222 * thick),
                color(WAX, light)))
        loops.append(loop)
    part.skin(loops)
    # A fat drop at the end of each.
    for way, long in DRIPS:
        tilt = (0.49 + long) * 1.25
        part.dome(WAX, put((math.sin(tilt) * math.sin(way) * 0.232, 0.21 + math.cos(tilt) * 0.2, math.sin(tilt) * math.cos(way) * 0.218), scale=(0.042, 0.046, 0.042)), 0.12, 0.08, 10, 6)
    # The stub that is left, and its wick.
    part.lathe([(0.395, 0.115, -0.05), (0.43, 0.082, 0.02), (0.53, 0.074, 0.1), (0.546, 0.066, 0.2), (0.535, 0.04, -0.1), (0.53, 0.0, -0.15)], WAX, 12)
    part.lathe([(0.52, 0.009, 0.0), (0.565, 0.007, 0.0), (0.567, 0.0, 0.0)], SOCKET, 6)
    part.make()


def make_flame():
    part = Part("Flame")
    part.lathe([(-0.005, 0.0, 0.3), (0.008, 0.038, 0.2), (0.04, 0.055, 0.1), (0.08, 0.04, -0.02), (0.125, 0.016, -0.08), (0.165, 0.0, -0.1)], (0xFF, 0xBE, 0x58), 10)
    part.make()


start()
make_body()
make_head()
make_flame()
save("patrol.glb")
