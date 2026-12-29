"""Makes the sounds of the game, src/audio/*.ogg, from nothing: no recordings.
python tools/make_sounds.py
Needs numpy and ffmpeg. Not part of the game.

A golden skull that drops onto the ribbon after a room: a knock of bone, a low thump, dust, and a dull note. There is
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


def drum(pitch, ring=0.3, attack=0.007):
    """Low and soft. The higher parts let the small speaker of a phone suggest what it can't play."""
    t = np.arange(int((ring + 0.05) * RATE)) / RATE
    turn = TAU * pitch * (t + 0.012 * (1 - np.exp(-t / 0.03)))
    sound = np.sin(turn) + 0.4 * np.sin(2 * turn) * np.exp(-t * 6 / ring) + 0.2 * np.sin(3 * turn) * np.exp(-t * 12 / ring)
    return sound * np.exp(-6.9 * t / ring) * np.sin(np.minimum(1, t / attack) * np.pi / 2) ** 2


def dust(seconds, low, high):
    """What it throws up: air that is there at once and settles."""
    count = int(seconds * RATE)
    t = np.arange(count) / RATE
    air = band(rng.normal(size=count), low, high)
    return air / np.abs(air).max() * np.exp(-6.9 * t / seconds) * np.minimum(1, t / 0.002)


def key(number):
    return 440 * 2 ** ((number - 69) / 12)


def skull(number):
    """The first is only a knock. The notes climb, and the last one lands on a whole chord."""
    full = number / 3
    notes = [(50,), (50, 57), (50, 57, 65), (50, 57, 62, 66)][number]
    knock = struck(390 * (1 - 0.05 * number), ((1, 1, 0.09), (1.72, 0.6, 0.06), (2.81, 0.4, 0.04), (4.6, 0.25, 0.02)), 0.12, 0.0008)
    parts = [(knock, 1, 0), (dust(0.012, 1200, 6000), 0.35, 0), (drum(88 - 6 * number, 0.2 + 0.1 * full, 0.002), 0.6, 0),
        (dust(0.22 + 0.1 * full, 300, 2600), 0.14 + 0.06 * full, 0.008)]
    for note in notes:
        ring = struck(key(note), ((1, 1, 0.5 + 0.5 * full), (2, 0.6, 0.4), (3.01, 0.35, 0.25), (5.4, 0.08, 0.08)), 0.6 + 0.5 * full, 0.003)
        parts.append((ring, (0.2 + 0.12 * full) / len(notes) ** 0.5, 0))
    return room(mix(*parts), 0.14 + 0.08 * full, 0.5 + 0.4 * full)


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
        save(skull(i), "skull_%d" % (i + 1), -13 + i)
