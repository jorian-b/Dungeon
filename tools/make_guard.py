"""Models the guard: src/art/guard.glb. Run it after changing the shape, and run Godot's --import after it:

    & "C:/Program Files/Blender Foundation/Blender 5.3/blender.exe" -b --factory-startup -P tools/make_guard.py

A heavy chess piece: a stiff bell of leather on an iron foot, without folds. He has no bones: src/game/heft.gd rocks
him as a whole. Four parts, each around a point of its own that CharacterArt knows: the body around the middle of the
foot, the head around the neck, the shield around its middle and the sword around the fist.
"""
import math
import os
import sys

from mathutils import Vector

sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from blender_kit import *  # noqa: E402

# How high and how wide the leather is, from the neck down.
BELL = [(0.5, 0.125), (0.44, 0.15), (0.36, 0.172), (0.27, 0.203), (0.18, 0.246), (0.105, 0.284)]


def make_body():
    part = Part("Body")
    part.lathe([(y, wide, -0.42 * smooth(0.36, 0.45, y) - 0.2 * smooth(0.3, 0.1, y)) for y, wide in BELL], LEATHER, 28)
    # The iron foot, with a round edge to rock on. Much darker than his cap: in that colour it was lost against the floor.
    part.lathe([(0.1, 0.27, -0.6), (0.122, 0.288, -0.36), (0.112, 0.305, -0.3), (0.08, 0.316, -0.42), (0.035, 0.316, -0.52),
        (0.008, 0.302, -0.62), (0.0, 0.27, -0.7), (0.0, 0.0, -0.7)], ARMOR, 28)
    # One seam down the front.
    loops = []
    for i in range(6):
        y, wide = between(BELL, 0.1 + 0.88 * i / 5)
        loops.append([part.add((x, y, wide + z), color(LEATHER, -0.5)) for x, z in ((-0.009, -0.012), (-0.007, 0.005), (0.007, 0.005), (0.009, -0.012))])
    part.skin(loops)
    part.make()


def make_head():
    part = Part("Head")
    # The skull: round on top, drawn in below the cheekbones.
    SIDES, ROWS = 20, 9
    loops = []
    for r in range(ROWS + 1):
        up = math.cos(math.pi * (0.32 + 0.68 * r / ROWS))
        out = math.sqrt(max(0.0, 1 - up * up))
        loop = []
        for i in range(SIDES if r < ROWS else 1):
            angle = math.tau * i / SIDES
            side, front = math.sin(angle), math.cos(angle)
            narrow = 1 - 0.2 * smooth(-0.35, -0.9, up) * max(0.0, front)
            loop.append(part.add((side * out * 0.236 * narrow, 0.21 + up * 0.205, front * out * 0.222),
                color(BONE, -0.3 * smooth(-0.1, -0.9, up) - 0.22 * smooth(0.12, 0.45, up))))
        loops.append(loop)
    part.skin(loops)
    # The jaw, a little narrower at the chin.
    loops = []
    for y, wide, deep, light in ((0.115, 0.118, 0.1, -0.12), (0.06, 0.122, 0.104, -0.04), (0.005, 0.108, 0.094, -0.12), (-0.018, 0.085, 0.074, -0.32)):
        loop = []
        for i in range(16):
            s, c = math.sin(math.tau * i / 16), math.cos(math.tau * i / 16)
            square = lambda v: math.copysign(abs(v) ** 0.55, v)
            loop.append(part.add((square(s) * wide, y, 0.09 + square(c) * deep), color(BONE, light)))
        loops.append(loop)
    loops.append([part.add((0, -0.022, 0.09), color(BONE, -0.35))])
    part.skin(loops)
    dark = lambda up: color(SOCKET)
    # Three gaps between the teeth.
    for x in (-0.05, 0.0, 0.05):
        part.ball((x, 0.032, 0.19), (0.007, 0.03, 0.008), dark, 6, 4)
    for side in (-1, 1):
        part.ball((side * 0.09, 0.2, 0.188), (0.064, 0.07, 0.04), dark, 14, 7)
    part.ball((0, 0.115, 0.203), (0.021, 0.028, 0.014), dark, 8, 5)

    # The cap: snug on the skull, with a rolled rim just above the eyes.
    part.lathe([(0.275, 0.24, -0.5), (0.272, 0.262, -0.15), (0.288, 0.279, 0.12), (0.31, 0.281, 0.3), (0.326, 0.268, 0.26), (0.325, 0.252, -0.1),
        (0.36, 0.243, 0.0), (0.4, 0.215, 0.02), (0.435, 0.165, 0.05), (0.457, 0.095, 0.07), (0.464, 0.0, 0.08)], ARMOR, 26, squash=0.95)
    # A gold ridge from the brow over the top to the back: the line he looks along.
    loops = []
    STEPS = 14
    for i in range(STEPS + 1):
        t = i / STEPS
        angle = math.pi * (0.045 + 0.91 * t)
        over = Vector((0, 0.315 + math.sin(angle) ** 0.9 * 0.149, math.cos(angle) * 0.24))
        out = Vector((0, math.sin(angle), math.cos(angle) * 0.8)).normalized()
        tall = 0.03 * math.sin(math.pi * (0.06 + 0.88 * t)) ** 0.5
        loops.append([part.add(over + Vector((x, 0, 0)) + out * h, color(GOLD, light))
            for x, h, light in ((-0.024, -0.015, -0.25), (-0.019, tall * 0.75, -0.05), (0, tall, 0.12), (0.019, tall * 0.75, -0.05), (0.024, -0.015, -0.25))])
    part.skin(loops)
    # The nose guard, between the eyes.
    loops = []
    for y, wide, z in ((0.31, 0.026, 0.262), (0.25, 0.024, 0.254), (0.185, 0.021, 0.243), (0.168, 0.012, 0.236)):
        loops.append([part.add((x * wide, y, z + d), color(ARMOR, light)) for x, d, light in ((-1, -0.018, -0.2), (-0.8, 0.004, 0.0), (0, 0.011, 0.22), (0.8, 0.004, 0.0), (1, -0.018, -0.2))])
    loops.append([part.add((0, 0.163, 0.23), color(ARMOR, -0.2))])
    part.skin(loops)
    part.make()


def ahead(p):
    """From standing on end to facing the front."""
    return Vector((p.x, -p.z, p.y))


def make_shield():
    part = Part("Shield")
    part.lathe([(-0.025, 0.0, -0.45), (-0.025, 0.165, -0.4), (-0.012, 0.184, -0.1), (0.01, 0.188, 0.2), (0.026, 0.176, 0.3), (0.022, 0.158, -0.12),
        (0.036, 0.11, 0.0), (0.046, 0.06, 0.03), (0.046, 0.0, 0.03)], ARMOR, 24, ahead)
    part.lathe([(0.035, 0.066, -0.2), (0.058, 0.06, 0.0), (0.082, 0.036, 0.15), (0.09, 0.0, 0.2)], GOLD, 14, ahead)
    part.make()


def make_sword():
    part = Part("Sword")
    part.ball((0, -0.02, 0), (0.062, 0.058, 0.06), lambda up: color(BONE, -0.12 + 0.1 * up), 12, 7)
    part.lathe([(-0.085, 0.024, -0.1), (0.08, 0.024, -0.1)], WOOD, 8, ahead)
    part.ball((0, 0, -0.095), (0.034, 0.034, 0.03), lambda up: color(GOLD, 0.1 * up), 10, 6)
    loops = []
    for x, r in ((-0.09, 0.0), (-0.084, 0.02), (-0.04, 0.021), (0, 0.025), (0.04, 0.021), (0.084, 0.02), (0.09, 0.0)):
        loops.append([part.add((x, math.sin(math.tau * i / 8) * r, 0.082 + math.cos(math.tau * i / 8) * r), color(GOLD, 0.12 * math.sin(math.tau * i / 8)))
            for i in range(8 if r else 1)])
    part.skin(loops)
    # A ridge down the middle of both its sides: four flat faces, each with its own corners.
    blade = [(0.095, 0.035), (0.36, 0.033), (0.41, 0.026), (0.475, 0.0)]
    for up in (1, -1):
        for edge in (1, -1):
            shade = 0.06 if edge > 0 else -0.13
            rows = [(part.add((0, up * 0.016 * min(1, wide / 0.03), z), color(STEEL, shade)), part.add((edge * wide, 0, z), color(STEEL, shade)))
                for z, wide in blade]
            for (a, b), (c, d) in zip(rows, rows[1:]):
                part.face(*((a, c, d, b) if edge * up > 0 else (a, b, d, c)), flat=True)
    part.make()


start()
make_body()
make_head()
make_shield()
make_sword()
save("guard.glb")
