"""Makes the sounds of the game, src/audio/*.ogg.
python tools/make_sounds.py
Needs numpy and ffmpeg. Not part of the game.

A golden skull that drops onto the ribbon after a room, as heavy as a boulder: air rushes in while it falls, a hard hit,
and grit and dust that settle. There is one for each skull a room can have, and each is deeper than the one before.
The hits and the grit are recordings in tools/recordings: slam_02 and slam_04 come from "100 CC0 SFX" and stones_01 from
"80 CC0 RPG SFX", both public domain (CC0) and from OpenGameArt."""

import os
import subprocess

import numpy as np

RATE = 44100
HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(os.path.dirname(HERE), "src", "audio")
TAU = 2 * np.pi
## How long it falls before it hits: StarBanner.FALL.
FALL = 0.2
rng = np.random.default_rng()
# The chance of the version that the user picked, so that this makes that very sound.
rng.bit_generator.state = {"bit_generator": "PCG64", "has_uint32": 0, "uinteger": 0, "state": {
    "state": 140741490443080768077363335303705644215, "inc": 233193750087604940414945475171846202189}}


def band(sound, low=0, high=1e9):
    pitches = np.fft.rfftfreq(len(sound), 1 / RATE)
    parts = np.fft.rfft(sound) / np.sqrt(1 + (pitches / high) ** 6)
    if low:
        parts /= np.sqrt(1 + (low / np.maximum(pitches, 1)) ** 6)
    return np.fft.irfft(parts, len(sound))


def recording(name, speed, seconds=None, low=0, high=1e9):
    """From the moment it hits. A speed below 1 also makes it lower."""
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", os.path.join(HERE, "recordings", name + ".ogg"), "-ac", "1", "-ar", str(RATE),
        "-f", "f32le", "-"], capture_output=True, check=True).stdout
    sound = np.frombuffer(raw, np.float32).astype(float)
    sound = np.interp(np.arange(0, len(sound) - 1, speed), np.arange(len(sound)), sound)
    sound = band(np.pad(sound, (0, 2000)), low, high)
    hit = np.argmax(np.abs(sound) > np.abs(sound).max() * 0.25)
    sound = sound[max(0, hit - 90):]
    sound[:80] *= np.linspace(0, 1, 80)
    if seconds:
        sound = sound[:int(seconds * RATE)]
        sound = sound * np.exp(-np.maximum(0, np.arange(len(sound)) / RATE - seconds * 0.35) * 6 / seconds)
    sound[-400:] *= np.linspace(1, 0, 400)
    return sound / np.abs(sound).max()


def weight(pitch, ring):
    """The low end. It starts higher and sinks at once."""
    t = np.arange(int((ring + 0.05) * RATE)) / RATE
    turn = TAU * pitch * (t + 2.2 * 0.012 * (1 - np.exp(-t / 0.012)))
    return np.sin(turn) * np.exp(-6.9 * t / ring) * np.minimum(1, t / 0.0015)


def body(pitch, ring):
    """Many short tones that don't fit together: a solid thing, not a note."""
    t = np.arange(int(ring * 1.6 * RATE)) / RATE
    sound = np.zeros(len(t))
    for i in range(26):
        tone = pitch * rng.uniform(1, 7)
        sound += rng.uniform(0.4, 1) * np.sin(TAU * tone * t + rng.uniform(0, TAU)) * np.exp(-6.9 * t / (ring * (pitch / tone) ** 0.6)) \
            * (pitch / tone) ** 0.5
    sound *= np.minimum(1, t / 0.0008)
    return sound / np.abs(sound).max()


def air(seconds, low, high):
    count = int(seconds * RATE)
    t = np.linspace(0, 1, count)
    sound = band(rng.normal(size=count), low, high)
    return sound / np.abs(sound).max() * t ** 3 * np.minimum(1, (1 - t) / 0.04)


def dust(seconds, low, high):
    count = int(seconds * RATE)
    t = np.arange(count) / RATE
    sound = band(rng.normal(size=count), low, high)
    return sound / np.abs(sound).max() * np.minimum(1, t / 0.02) * np.exp(-5 * t / seconds) * np.minimum(1, (seconds - t) / 0.05)


def mix(*parts):
    """Each part is a sound, how loud, and how many seconds after the hit."""
    total = np.zeros(max(int((FALL + after) * RATE) + len(sound) for sound, _, after in parts))
    for sound, loud, after in parts:
        start = int((FALL + after) * RATE)
        total[start:start + len(sound)] += sound * loud
    return total


def skull(number):
    return mix((air(FALL, 150, 900), 0.16 + 0.03 * number, -FALL), (recording("slam_02", 0.68 - 0.04 * number, 0.45), 1, 0),
        (recording("slam_04", 0.7), 0.7, 0), (weight(54 - 3 * number, 0.34 + 0.05 * number), 1.1, 0), (body(95 - 6 * number, 0.18), 0.45, 0),
        (recording("stones_01", 0.5, 0.6, 150, 2500), 0.12 + 0.06 * number, 0.09),
        (dust(0.7 + 0.15 * number, 110, 1300), 0.26 + 0.06 * number, 0.02))


def save(sound, name, loud):
    # As loud as the loudest 20 milliseconds of it, and pushed a little, which makes the hit denser.
    size = RATE // 50
    whole = sound[:len(sound) // size * size].reshape(-1, size)
    sound = sound * 10 ** (loud / 20) / np.sqrt((whole ** 2).mean(1)).max()
    sound = np.tanh(sound * 1.15) * 0.93
    subprocess.run(["ffmpeg", "-y", "-v", "error", "-f", "f32le", "-ar", str(RATE), "-ac", "1", "-i", "-", "-map_metadata", "-1",
        "-c:a", "libvorbis", "-q:a", "6", "-serial_offset", "1", "-fflags", "+bitexact", "-flags:a", "+bitexact",
        os.path.join(OUT, name + ".ogg")], input=sound.astype(np.float32).tobytes(), check=True)


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    for i in range(4):
        save(skull(i), "skull_%d" % (i + 1), -7 + 0.8 * i)
