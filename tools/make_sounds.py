"""Makes the sounds of the game, src/audio/*.ogg, from nothing: no recordings.
python tools/make_sounds.py
Needs numpy and ffmpeg. Not part of the game.

Breath, low drums and muffled wood, all in one dark stone room. Soft on purpose: a sound tells something and is gone.
Every sound comes in a number of variations, so that the game never plays the same one twice in a row. How loud each
is in the game is set in src/game/sounds.gd: here they are all made equally loud."""

import os
import subprocess

import numpy as np

RATE = 44100
OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "src", "audio")
TAU = 2 * np.pi
rng = np.random.default_rng(11)


def around(value, spread):
    """This value, a little higher or lower every time."""
    return value * (1 + rng.uniform(-spread, spread))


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


def wood(pitch, ring=0.08):
    return struck(pitch, ((1, 1, ring), (2.57, 0.4, ring * 0.6), (4.3, 0.15, ring * 0.35)), ring + 0.03)


def stone(pitch, ring=0.07):
    return struck(pitch, ((1, 1, ring), (1.83, 0.7, ring * 0.7), (3.1, 0.5, ring * 0.5), (4.7, 0.25, ring * 0.3)), ring + 0.02, 0.001)


def hum(first, last, seconds, peak):
    """A low tone that glides and swells."""
    t = np.linspace(0, 1, int(seconds * RATE))
    turn = TAU * np.cumsum(first * (last / first) ** t) / RATE
    return (np.sin(turn) + 0.2 * np.sin(2 * turn)) * _swell(t, peak, 1.5)


def breath(seconds, peak, first, last, width=1.0):
    """Air whose colour glides from one pitch to another."""
    count = int(seconds * RATE)
    noise = rng.normal(size=count + 4096)
    sound = np.zeros(count + 4096)
    window = np.hanning(2048)
    pitches = np.maximum(np.fft.rfftfreq(2048, 1 / RATE), 20)
    for i in range(0, count + 2048, 512):
        middle = first * (last / first) ** min(1, i / count)
        parts = np.fft.rfft(noise[i:i + 2048] * window) * np.exp(-(np.log2(pitches / middle) / width) ** 2)
        sound[i:i + 2048] += np.fft.irfft(parts, 2048) * window
    sound = sound[:count] * _swell(np.linspace(0, 1, count), peak, 2)
    return sound / np.abs(sound).max()


def _swell(t, peak, bend):
    return np.where(t < peak, t / peak, (1 - t) / (1 - peak)) ** bend


def spotted():
    # Two tones that rub against each other, over two heartbeats.
    low = around(158, 0.03)
    return room(mix((drum(around(68, 0.04), 0.24), 0.8, 0), (drum(around(73, 0.04), 0.24), 0.6, around(0.18, 0.08)),
        (hum(low, low * 1.12, 0.46, 0.3), 0.32, 0.02), (hum(low * 1.06, low * 1.19, 0.46, 0.3), 0.32, 0.02)))


def stab():
    # Next to nothing: a flick of cloth and a small, dull tap. Bones, a thump and an echo were too much.
    return room(band(mix((breath(0.075, 0.6, around(700, 0.12), around(1500, 0.12), 0.8), 0.45, 0),
        (drum(around(150, 0.08), 0.07, 0.004), 0.7, 0.055)), 0, 2200), 0.1, 0.3)


def caught():
    # The light goes out: a dull thump and air that sinks away.
    return room(mix((drum(around(64, 0.05), 0.42, 0.01), 1, 0), (breath(0.42, 0.08, 800, 170), 0.26, 0),
        (hum(around(200, 0.04), 82, 0.45, 0.08), 0.22, 0.02)), 0.3, 0.8)


def pebble():
    pitch = around(780, 0.1)
    return room(band(mix((stone(pitch), 1, 0), (drum(190, 0.05, 0.002), 0.3, 0), (stone(pitch * 1.07, 0.045), 0.22, around(0.14, 0.1))), 0, 2800), 0.6, 1.1)


def spikes():
    pitch = around(600, 0.08)
    return room(mix((breath(0.15, 0.85, 260, around(1300, 0.1), 0.8), 0.55, 0), (drum(around(98, 0.06), 0.1), 0.7, 0.125),
        (struck(pitch, ((1, 1, 0.14), (1.48, 0.7, 0.11), (2.09, 0.5, 0.08)), 0.18), 0.1, 0.125)), 0.2, 0.6)


def shadow_step():
    # Breathed in, and out again behind someone.
    return room(mix((breath(0.2, 0.9, 380, around(1900, 0.1)), 0.7, 0), (drum(around(74, 0.05), 0.2), 0.45, 0.19),
        (breath(0.34, 0.14, around(1400, 0.1), 260), 0.45, 0.2)))


def step():
    # A felt key, barely a note.
    pitch = around(rng.choice([138.6, 146.8, 155.6]), 0.02)
    tap = struck(pitch, ((1, 1, 0.11), (3.93, 0.2, 0.035)), 0.13, 0.004)
    return band(mix((tap, 1, 0), (breath(0.055, 0.25, around(850, 0.15), 450), around(0.35, 0.3), 0)), 0, 1500)


def solved():
    # A low chord that opens. The variations end on another note of it.
    top = [66, 69, 64][solved.made % 3]
    solved.made += 1
    parts = [(drum(73, 0.35, 0.012), 0.35, 0)]
    for i, key in enumerate((50, 57, 62, top)):
        pitch = 440 * 2 ** ((key - 69) / 12)
        parts.append((struck(pitch, ((1, 1, 1.4), (2, 0.25, 0.8), (3, 0.08, 0.5)), 1.45, 0.05), 0.4, i * around(0.1, 0.08)))
    return room(mix(*parts), 0.3, 1.0)


solved.made = 0


def save(sound, name):
    # As loud as the loudest 20 milliseconds of it.
    size = RATE // 50
    whole = np.pad(sound, (0, size))[:(len(sound) + size) // size * size].reshape(-1, size)
    sound = sound * 10 ** (-14 / 20) / np.sqrt((whole ** 2).mean(1)).max()
    if np.abs(sound).max() > 0.95:
        sound = np.tanh(sound / 0.95) * 0.95
    path = os.path.join(OUT, name + ".ogg")
    subprocess.run(["ffmpeg", "-y", "-v", "error", "-f", "f32le", "-ar", str(RATE), "-ac", "1", "-i", "-", "-map_metadata", "-1",
        "-c:a", "libvorbis", "-q:a", "3", "-serial_offset", "1", "-fflags", "+bitexact", "-flags:a", "+bitexact", path],
        input=sound.astype(np.float32).tobytes(), check=True)


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    for make, count in ((spotted, 4), (stab, 5), (caught, 4), (pebble, 4), (spikes, 5), (shadow_step, 3), (step, 8), (solved, 3)):
        for i in range(count):
            save(make(), "%s_%d" % (make.__name__, i + 1))
