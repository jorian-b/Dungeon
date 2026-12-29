"""Models the rogue: src/art/rogue.glb. Run it after changing the shape, and run Godot's --import after it:

    & "C:/Program Files/Blender Foundation/Blender 5.3/blender.exe" -b --factory-startup -P tools/make_rogue.py

Everything here is in the coordinates of the game: y is up, the front points along +z and a tile is 1 wide.
There are four parts, each around a point of its own that CharacterArt knows: the robe (and the torn one it has in
stealth) around the feet, the hood around the neck, the scarf around the neck, and the fist with the dagger around
the fist. The robe, the hood and the scarf have bones, which src/game/flow.gd moves:

    hem_0 to hem_7       round the hem, the first in front and on towards the left hand (+x). They only shift.
    tip_0 to tip_2       along the tip of the hood
    left_0 .., right_0 ..  along the two tails of the scarf

The colours are stored in the corners, as sRGB, with the shade that falls in folds and under things worked in.
"""
import math
import os
import sys

from mathutils import Vector

sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from blender_kit import *  # noqa: E402

HEMS = 8
TATTERS = 8


def along_chain(names, t):
    """The weights at t along a chain of bones that starts at 0 and ends at 1. The first bone takes over softly."""
    x = t * len(names)
    weights = {}
    for i, name in enumerate(names):
        start = smooth(i - 0.45, i + 0.45, x)
        end = smooth(i + 0.55, i + 1.45, x) if i < len(names) - 1 else 0.0
        weights[name] = start - end
    return weights


# The robe

def hem_weights(angle, amount):
    x = (angle / math.tau * HEMS) % HEMS
    i = int(x)
    f = x - i
    return {"hem_%d" % i: amount * (1 - f), "hem_%d" % ((i + 1) % HEMS): amount * f}


def fold(angle):
    """How far the cloth stands out, from -1 to 1. Folds of uneven width, so it is no gear wheel."""
    return 0.62 * math.sin(7 * angle + 0.9 * math.sin(2 * angle + 0.6)) + 0.38 * math.sin(4 * angle + 1.3)


def make_robe(rig, bones, torn):
    SIDES = 48 if torn else 42
    part = Part("Ghost" if torn else "Robe")
    # How high, how wide, and how deep the folds are there.
    line = [(0.56, 0.12, 0.0), (0.47, 0.158, 0.0), (0.38, 0.187, 0.001), (0.29, 0.214, 0.002), (0.2, 0.243, 0.004),
            (0.11, 0.272, 0.006), (0.05, 0.29, 0.008), (0.012, 0.296, 0.009)]
    rows = 10
    loops = []
    for r in range(rows + 1):
        t = r / rows
        high, wide, deep = between(line, t)
        loop = []
        for i in range(SIDES):
            angle = math.tau * i / SIDES
            out = fold(angle)
            y, w = high, wide + deep * out
            alpha = 1.0
            if torn:
                # Long uneven tatters: the hem hangs down in points.
                x = i / SIDES * TATTERS
                point = 1 - abs(x % 1 - 0.5) * 2
                long = (0.36, 0.2, 0.44, 0.27)[int(x) % 4]
                bottom = 0.21 - long * point ** 0.8
                y = 0.56 + (bottom - 0.56) * t
                w = between(line, min((0.56 - y) / 0.548, 1.0))[1] * (1 - 0.12 * smooth(0.2, -0.2, y)) + deep * 0.5 * out
                alpha = min(max((y + 0.12) / 0.46, 0.0), 1.0)
            else:
                # The hem lifts a little where the cloth stands out.
                y += 0.007 * smooth(0.75, 1.0, t) * (out + 1)
            light = -0.36 * smooth(0.5, 0.0, y) + 0.03 * out * smooth(0.1, 0.8, t) - 0.5 * smooth(0.36, 0.46, y)
            if not torn:
                light -= 0.12 * smooth(0.93, 1.0, t)
            loop.append(part.add((math.sin(angle) * w, y, math.cos(angle) * w),
                color(GREEN, max(-0.75, min(light, 0.25)), alpha), hem_weights(angle, smooth(0.15, 1.0, t))))
        loops.append(loop)
    if not torn:
        # The hem turns in, so it has some thickness and no light shows under it.
        for scale, y in ((0.93, 0.004), (0.55, 0.02)):
            loop = []
            for i in range(SIDES):
                angle = math.tau * i / SIDES
                w = (0.296 + 0.009 * fold(angle)) * scale
                loop.append(part.add((math.sin(angle) * w, y, math.cos(angle) * w), color(GREEN, -0.72),
                    hem_weights(angle, 1.0 if scale > 0.9 else 0.3)))
            loops.append(loop)
    part.rings([loop[::-1] for loop in loops])
    part.make(rig, bones)


# The hood

def make_hood(rig, bones):
    SIDES = 28
    part = Part("Hood")
    # One tube, from the rim round the face over the head to the end of the tip. Per ring: its middle (x, y, z), half
    # its width and height, which way it looks (up is positive), and how light it is.
    rim = [(0, 0.19, 0.17, 0.165, 0.15, 0, -0.45), (0, 0.19, 0.212, 0.172, 0.157, 0, -0.1),
           (0, 0.19, 0.236, 0.188, 0.173, 0, 0.3), (0, 0.192, 0.232, 0.207, 0.192, 0, 0.3),
           (0, 0.194, 0.206, 0.22, 0.206, 0, 0.12), (0, 0.196, 0.18, 0.221, 0.208, 0, -0.12)]
    crown = [(0, 0.2, 0.15, 0.24, 0.227, 0, 0.08), (0, 0.206, 0.075, 0.273, 0.262, 0, 0.12),
             (0, 0.212, -0.02, 0.282, 0.272, 0.05, 0.12), (0, 0.226, -0.11, 0.255, 0.248, 0.18, 0.12),
             (0, 0.256, -0.19, 0.2, 0.198, 0.35, 0.12), (0.002, 0.292, -0.255, 0.142, 0.143, 0.42, 0.1),
             (0.006, 0.322, -0.315, 0.1, 0.1, 0.3, 0.1), (0.014, 0.333, -0.375, 0.072, 0.07, -0.05, 0.08),
             (0.026, 0.318, -0.43, 0.051, 0.049, -0.6, 0.06), (0.041, 0.277, -0.466, 0.032, 0.031, -1.15, 0.03),
             (0.055, 0.226, -0.475, 0.013, 0.013, -1.5, 0.0)]
    rings = list(rim) + [between(crown, i / 15) for i in range(16)]
    tip_from = len(rim) + 6
    loops = []
    for n, (x, y, z, wide, high, up, light) in enumerate(rings):
        t = max(0.0, (n - tip_from) / (len(rings) - 1 - tip_from))
        weights = along_chain(TIP, t) if t > 0 else None
        loop = []
        for i in range(SIDES):
            angle = math.tau * i / SIDES
            a, b = math.sin(angle) * wide, math.cos(angle) * high
            shade = light
            if n >= len(rim):
                # Lighter on top, darker below, and a crease on both sides where the tip leaves the head.
                shade += 0.06 * math.cos(angle) - 0.3 * smooth(-0.1, -0.95, math.cos(angle))
                shade -= 0.16 * smooth(0.45, 0.0, abs(math.cos(angle) - 0.1)) * smooth(-0.13, -0.22, z) * smooth(-0.36, -0.27, z)
            # The rim hangs over a little at the top, which hides the eyes from behind.
            over = 0.036 * max(0.0, math.cos(angle)) ** 1.5 if n < len(rim) else 0.0
            loop.append(part.add((x + a, y + b * math.cos(up), z + b * math.sin(up) + over), color(GREEN, shade), weights))
        loops.append(loop)
    end = rings[-1]
    loops.append([part.add((end[0] + 0.004, end[1] - 0.012, end[2]), color(GREEN, 0.0), along_chain(TIP, 1.0))])
    part.rings(loops)

    # The dark of the face: a dome that comes out a little past the rim, so the eyes show from the side too.
    loops = []
    for out, z in ((1.04, 0.175), (0.93, 0.232), (0.74, 0.264), (0.42, 0.287), (0, 0.295)):
        loops.append([part.add((math.sin(math.tau * i / SIDES) * 0.17 * out, 0.19 + math.cos(math.tau * i / SIDES) * 0.155 * out, z),
            color(FACE, 0.0)) for i in range(SIDES if out else 1)])
    part.rings([loop[::-1] for loop in loops])
    part.make(rig, bones)


# The scarf

def make_scarf(rig, bones, tails):
    part = Part("Scarf")
    # Two turns of cloth round the neck, each tipped another way, so one crosses over the other.
    for wide, deep, y, tip, roll, thick, tall, light in (
            (0.196, 0.19, -0.026, 0.10, 0.06, 0.047, 0.054, -0.1), (0.206, 0.2, 0.026, 0.075, -0.07, 0.046, 0.05, 0.05)):
        SIDES, EDGE = 26, 8
        loops = []
        for i in range(SIDES):
            angle = math.tau * i / SIDES
            s, c = math.sin(angle), math.cos(angle)
            puff = 1 + 0.1 * math.sin(3 * angle + roll * 20)
            loop = []
            for j in range(EDGE):
                around = math.tau * j / EDGE
                out, up = math.cos(around) * thick * puff, math.sin(around) * tall * puff
                shade = light + 0.12 * math.sin(around) - 0.35 * smooth(-0.3, -1.0, math.sin(around)) - 0.05 * math.sin(5 * angle)
                loop.append(part.add((s * (wide + out), y + up - tip * c * 0.45 + roll * s * 0.35, c * (deep + out)), color(GOLD, shade)))
            loops.append(loop)
        part.rings([loop[::-1] for loop in loops + [loops[0]]])
    # The knot the tails come out of.
    part.ball((-0.01, -0.012, -0.232), (0.062, 0.055, 0.04), lambda up: color(GOLD, 0.02 + 0.14 * up), 10, 6)
    for names, line in tails:
        ROWS = 8
        loops = []
        for r in range(ROWS + 1):
            t = r / ROWS
            at = Vector(between(line, t))
            way = (Vector(between(line, t + 0.02)) - Vector(between(line, t - 0.02))).normalized()
            side = way.cross(Vector((0, 0.35, -1))).normalized()
            out = side.cross(way).normalized()
            wide = 0.036 + 0.036 * smooth(0.0, 0.8, t)
            loop = []
            # A flat strip with a crease down its middle.
            for a, b, light in ((-1, 0, -0.12), (-0.5, 0.017, 0.06), (0, 0.007, -0.14), (0.5, 0.017, 0.06), (1, 0, -0.12), (0, -0.012, -0.35)):
                slant = way * (0.022 * a * smooth(0.8, 1.0, t))
                loop.append(part.add(at + side * a * wide + out * b + slant, color(GOLD, light - 0.12 * smooth(0.25, 0, t)), along_chain(names, t)))
            loops.append(loop)
        part.rings(loops)
        part.face(*loops[-1][::-1], flat=True)
    part.make(rig, bones)


# The fist and the dagger. The blade points down, out from under the fist.

def make_dagger():
    part = Part("Dagger")
    glove = lambda up: color(GREEN, 0.02 + 0.16 * up)
    part.ball((0, 0, 0), (0.078, 0.07, 0.074), glove, 12, 7)
    # The thumb lies over the grip.
    part.ball((0.03, 0.034, 0.05), (0.047, 0.028, 0.034), lambda up: color(GREEN, 0.1 + 0.12 * up), 8, 5)

    def turned(line, sides, rgb, flat=False, squash=1.0):
        loops = [[part.add((math.cos(-math.tau * i / sides) * w * squash, y, math.sin(-math.tau * i / sides) * w), color(rgb, light))
            for i in range(sides if w else 1)] for y, w, light in line]
        part.rings(loops, flat)
    turned([(-0.1, 0.026, -0.2), (0.1, 0.026, -0.1)], 8, WOOD)
    part.ball((0, 0.112, 0), (0.038, 0.034, 0.038), lambda up: color(GOLD, 0.1 * up), 10, 6)
    # The guard: thick in the middle, its ends a little down.
    loops = []
    for z, y, r in ((-0.088, -0.106, 0.0), (-0.082, -0.106, 0.018), (-0.04, -0.097, 0.021), (0.0, -0.093, 0.026),
            (0.04, -0.097, 0.021), (0.082, -0.106, 0.018), (0.088, -0.106, 0.0)):
        loops.append([part.add((math.cos(math.tau * i / 8) * r * 1.15, y + math.sin(math.tau * i / 8) * r, z), color(GOLD, 0.12 * math.sin(math.tau * i / 8)))
            for i in range(8 if r else 1)])
    part.rings(loops)
    # A leaf with a ridge down both its sides: four flat faces, each with its own corners.
    leaf = [(-0.1, 0.034), (-0.15, 0.043), (-0.21, 0.05), (-0.28, 0.042), (-0.35, 0.026), (-0.412, 0.0)]
    for side in (1, -1):
        for edge in (1, -1):
            shade = 0.05 if edge * side > 0 else -0.16
            rows = [(part.add((side * 0.017 * min(1, w / 0.03), y, 0), color(STEEL, shade)), part.add((0, y, edge * w), color(STEEL, shade)))
                for y, w in leaf]
            for (a, b), (c, d) in zip(rows, rows[1:]):
                part.face(*((a, b, d, c) if edge * side > 0 else (a, c, d, b)), flat=True)
    part.make()


TIP = ["tip_0", "tip_1", "tip_2"]
LEFT = ["left_0", "left_1", "left_2"]
RIGHT = ["right_0", "right_1", "right_2"]
ROOT = ("root", None, (0, 0, 0), (0, 0.1, 0))


def chain(names, points):
    return [(name, names[i - 1] if i else "root", points[i], points[i + 1]) for i, name in enumerate(names)]


def main():
    start()
    hems = [ROOT]
    for i in range(HEMS):
        angle = math.tau * i / HEMS
        at = (math.sin(angle) * 0.29, 0.03, math.cos(angle) * 0.29)
        hems.append(("hem_%d" % i, "root", at, (at[0], at[1] + 0.05, at[2])))
    rig = make_rig("RobeRig", hems)
    make_robe(rig, [b[0] for b in hems], False)
    make_robe(rig, [b[0] for b in hems], True)

    bones = [ROOT] + chain(TIP, [(0, 0.27, -0.21), (0.008, 0.327, -0.33), (0.026, 0.318, -0.43), (0.055, 0.22, -0.475)])
    make_hood(make_rig("HoodRig", bones), [b[0] for b in bones])

    lines = {"left": [(0.0, -0.02, -0.235), (0.035, -0.075, -0.285), (0.085, -0.16, -0.32), (0.125, -0.25, -0.345), (0.15, -0.335, -0.375)],
             "right": [(-0.02, -0.02, -0.235), (-0.05, -0.08, -0.29), (-0.07, -0.18, -0.325), (-0.085, -0.285, -0.35), (-0.09, -0.385, -0.38)]}
    bones = [ROOT]
    for names, key in ((LEFT, "left"), (RIGHT, "right")):
        bones += chain(names, [between(lines[key], i / 3) for i in range(4)])
    make_scarf(make_rig("ScarfRig", bones), [b[0] for b in bones], [(LEFT, lines["left"]), (RIGHT, lines["right"])])
    make_dagger()

    save("rogue.glb")


main()
