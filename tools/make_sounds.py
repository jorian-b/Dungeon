"""Makes the sounds of the game, src/audio/*.ogg, from nothing: no recordings.
python tools/make_sounds.py
Needs numpy and ffmpeg. Not part of the game.

A golden skull that drops onto the ribbon after a room: a heavy thud, a dull knock, dust, and a low note. There is
one for each skull a room can have, and each is fuller than the one before."""

import os
import subprocess

import numpy as np

RATE = 44100
OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "src", "audio")
TAU = 2 * np.pi
rng = np.random.default_rng(11)


def band(sound, low=0.0, high=1e9):
    pitches = np.fft.rfftfreq(len(sound), 1 / RATE)
    parts = np.fft.rfft(sound) / np.sqrt(1 + (pitches / high) ** 6)
    if low:
        parts /= np.sqrt(1 + (low / np.maximum(pitches, 1)) ** 6)
    return np.fft.irfft(parts, len(sound))


def room(sound, wet=0.26, seconds=0.75):
    """The stone room that every sound is in: a few early bounces and a dark tail."""
    count = int(seconds * RATE)
    t = np.arange(count) / RATE
    answer = band(rng.normal(size=count) * np.exp(-6.9 * t / seconds), 150, 2400) * np.cos(np.linspace(0, np.pi / 2, count)) ** 2
    answer /= np.sqrt((answer ** 2).sum())
    for delay, loud in ((0.013, 0.5), (0.023, 0.4), (0.037, 0.3)):
        answer[int(delay * RATE)] += loud
    total = len(sound) + count
    both = np.fft.irfft(np.fft.rfft(sound, total) * np.fft.rfft(answer, total), total) * wet
    both[:len(sound)] += sound
    end = np.where(np.abs(both) > np.abs(both).max() * 0.002)[0][-1] + 1
    both = both[:end]
    fade = min(9000, end // 3)
    both[-fade:] *= np.cos(np.linspace(0, np.pi / 2, fade)) ** 2
    return both


def mix(*parts):
    """Each part is a sound, how loud, and after how many seconds."""
    total = np.zeros(max(int(after * RATE) + len(sound) for sound, _, after in parts))
    for sound, loud, after in parts:
        start = int(after * RATE)
        total[start:start + len(sound)] += sound * loud
    return total


def struck(pitch, parts, seconds, attack=0.0015):
    """Something you knock on. Each part of it: how many times the pitch, how loud, how long it rings."""
    t = np.arange(int(seconds * RATE)) / RATE
    sound = sum(loud * np.sin(TAU * pitch * times * t) * np.exp(-6.9 * t / ring) for times, loud, ring in parts)
    return sound * np.minimum(1, t / attack) * np.minimum(1, (seconds - t) / 0.01)


def thud(pitch, ring):
    """Something heavy that comes down: it starts higher and sinks at once. It is pushed until it growls a little,
    for the small speaker of a phone can't play the low tone itself, only what lies above it."""
    t = np.arange(int((ring + 0.05) * RATE)) / RATE
    turn = TAU * pitch * (t + 1.6 * 0.022 * (1 - np.exp(-t / 0.022)))
    sound = np.sin(turn) * np.exp(-6.9 * t / ring) * np.minimum(1, t / 0.002)
    return np.tanh(sound * 3.2 + 0.9 * sound ** 2)


def dust(seconds, low, high):
    """What it throws up: air that is there at once and settles."""
    count = int(seconds * RATE)
    t = np.arange(count) / RATE
    air = band(rng.normal(size=count), low, high)
    return air / np.abs(air).max() * np.exp(-6.9 * t / seconds) * np.minimum(1, t / 0.002)


def key(number):
    return 440 * 2 ** ((number - 69) / 12)


def skull(number):
    """The weight is in the thud. The notes under it climb, and the last skull lands on a whole chord."""
    full = number / 3
    notes = [(38,), (38, 45), (38, 45, 53), (38, 45, 50, 54)][number]
    knock = struck(185 - 8 * number, ((1, 1, 0.12), (1.72, 0.8, 0.09), (2.81, 0.35, 0.05)), 0.15, 0.001)
    parts = [(thud(84 - 5 * number, 0.32 + 0.16 * full), 1, 0), (knock, 0.8, 0), (dust(0.03, 150, 1100), 0.4, 0),
        (dust(0.3 + 0.15 * full, 120, 900), 0.22 + 0.08 * full, 0.01)]
    for note in notes:
        ring = struck(key(note), ((1, 1, 0.6 + 0.5 * full), (2, 0.6, 0.45), (3.01, 0.3, 0.25)), 0.7 + 0.5 * full, 0.004)
        parts.append((ring, (0.2 + 0.14 * full) / len(notes) ** 0.5, 0))
    return band(room(mix(*parts), 0.16 + 0.08 * full, 0.5 + 0.4 * full), 35, 2600)


def save(sound, name, loud):
    # As loud as the loudest 20 milliseconds of it.
    size = RATE // 50
    whole = np.pad(sound, (0, size))[:(len(sound) + size) // size * size].reshape(-1, size)
    sound = sound * 10 ** (loud / 20) / np.sqrt((whole ** 2).mean(1)).max()
    if np.abs(sound).max() > 0.95:
        sound = np.tanh(sound / 0.95) * 0.95
    path = os.path.join(OUT, name + ".ogg")
    subprocess.run(["ffmpeg", "-y", "-v", "error", "-f", "f32le", "-ar", str(RATE), "-ac", "1", "-i", "-", "-map_metadata", "-1",
        "-c:a", "libvorbis", "-q:a", "5", "-serial_offset", "1", "-fflags", "+bitexact", "-flags:a", "+bitexact", path],
        input=sound.astype(np.float32).tobytes(), check=True)


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    for i in range(4):
        save(skull(i), "skull_%d" % (i + 1), -10 + i)
