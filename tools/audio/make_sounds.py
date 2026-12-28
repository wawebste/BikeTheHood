"""Makes every sound effect in sounds/ from scratch (no recordings).

Run it from the repository folder:

    python tools/audio/make_sounds.py

It only needs Python 3 and numpy. Every sound is built from noise, sine
waves and filters, so there are no outside licenses to track: the sounds are
part of this project (see sounds/LICENSE.md).

Loops are made with FFT filtering, which wraps around, so they repeat with no
click. Their WAV files carry a "smpl" chunk with the loop points, which Godot
reads on import (Loop Mode: Detect From WAV).

Change a recipe below and run it again to tweak a sound. The game picks the
new files up the next time the editor imports them.
"""

import os
import struct
import sys

import numpy as np

RATE = 44100
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "sounds")
rng = np.random.default_rng(7)


# ------------------------------------------------------------------ helpers

def t_axis(seconds):
    return np.arange(int(seconds * RATE)) / RATE


def noise(seconds):
    return rng.standard_normal(int(seconds * RATE))


def shape(x, gain_of_freq):
    """Filter x in the frequency domain. The filter wraps around (good for loops)."""
    spec = np.fft.rfft(x)
    f = np.fft.rfftfreq(len(x), 1.0 / RATE)
    return np.fft.irfft(spec * gain_of_freq(f), len(x))


def band(lo, hi, soft=1.0):
    """Smooth band-pass gain: lo and hi in Hz."""
    def g(f):
        f = np.maximum(f, 1.0)
        a = 1.0 / (1.0 + (lo / f) ** (2 * soft)) if lo > 0 else 1.0
        b = 1.0 / (1.0 + (f / hi) ** (2 * soft)) if hi > 0 else 1.0
        return a * b
    return g


def peak(center, width):
    def g(f):
        return np.exp(-0.5 * ((f - center) / width) ** 2)
    return g


def lowpass_noise(seconds, hi, lo=20.0):
    return shape(noise(seconds), band(lo, hi))


def env_ad(n, attack, decay, curve=1.0):
    """Attack then exponential decay, n samples long. Times in seconds."""
    t = np.arange(n) / RATE
    a = np.clip(t / max(attack, 1e-4), 0, 1)
    d = np.exp(-np.maximum(t - attack, 0) / max(decay, 1e-4))
    return (a ** curve) * d


def tone(freq_curve, amp=None):
    """Sine wave following a frequency curve (array, Hz)."""
    phase = 2 * np.pi * np.cumsum(freq_curve) / RATE
    y = np.sin(phase)
    return y if amp is None else y * amp


def place(buf, clip, at_seconds, gain=1.0):
    i = int(at_seconds * RATE)
    if i >= len(buf):
        return
    n = min(len(clip), len(buf) - i)
    buf[i:i + n] += clip[:n] * gain


def place_wrap(buf, clip, at_seconds, gain=1.0):
    """Like place, but anything past the end wraps to the start (for loops)."""
    i = int(at_seconds * RATE) % len(buf)
    idx = (np.arange(len(clip)) + i) % len(buf)
    np.add.at(buf, idx, clip * gain)


def fade(x, fin=0.005, fout=0.02):
    x = x.copy()
    a = int(fin * RATE)
    b = int(fout * RATE)
    if a:
        x[:a] *= np.linspace(0, 1, a)
    if b:
        x[-b:] *= np.linspace(1, 0, b)
    return x


def normalize(x, peak_db):
    p = np.max(np.abs(x))
    if p < 1e-9:
        return x
    return x / p * (10 ** (peak_db / 20.0))


def write(name, x, peak_db=-3.0, loop=False):
    x = normalize(x, peak_db)
    if not loop:
        x = fade(x, 0.002, 0.01)
    pcm = np.clip(np.round(x * 32767), -32768, 32767).astype("<i2").tobytes()
    chunks = b""
    fmt = struct.pack("<HHIIHH", 1, 1, RATE, RATE * 2, 2, 16)
    chunks += b"fmt " + struct.pack("<I", len(fmt)) + fmt
    chunks += b"data" + struct.pack("<I", len(pcm)) + pcm
    if loop:
        # smpl chunk with one forward loop over the whole sound.
        smpl = struct.pack("<9I", 0, 0, int(1e9 / RATE), 60, 0, 0, 0, 1, 0)
        smpl += struct.pack("<6I", 0, 0, 0, len(x) - 1, 0, 0)
        chunks += b"smpl" + struct.pack("<I", len(smpl)) + smpl
    data = b"RIFF" + struct.pack("<I", 4 + len(chunks)) + b"WAVE" + chunks
    path = os.path.join(OUT, name + ".wav")
    with open(path, "wb") as f:
        f.write(data)
    print("%-22s %5.2f s %s" % (name, len(x) / RATE, "loop" if loop else ""))


def click(length=0.006, bright=4000.0, body=None):
    """A tiny mechanical tick."""
    n = int(length * RATE)
    x = rng.standard_normal(n) * env_ad(n, 0.0003, length / 4)
    x = shape(np.pad(x, (0, n)), band(bright * 0.4, bright * 2.0))[: n * 2]
    if body:
        t = np.arange(len(x)) / RATE
        x += 0.6 * np.sin(2 * np.pi * body * t) * np.exp(-t / (length / 2))
    return x


# ------------------------------------------------------------------ the bike

def roll_asphalt():
    # Tires humming on smooth asphalt: low, soft rumble with a little grit.
    s = 3.0
    rumble = shape(noise(s), band(60, 380))
    grit = shape(noise(s), band(900, 3000)) * 0.12
    # Small pebbles popping now and then.
    pops = np.zeros(int(s * RATE))
    for _ in range(18):
        place_wrap(pops, click(0.004, 2500.0), rng.uniform(0, s), rng.uniform(0.05, 0.2))
    write("roll_asphalt", rumble + grit + pops, -4, loop=True)


def roll_grass():
    # Swishing through grass: airy, brushing noise that comes and goes.
    s = 3.0
    t = t_axis(s)
    swish = shape(noise(s), band(1200, 5500)) * 0.5
    wobble = 0.6 + 0.4 * np.sin(2 * np.pi * 3 * t / s * 3) * np.sin(2 * np.pi * 5 * t / s)
    rumble = shape(noise(s), band(40, 200)) * 0.8
    crackle = np.zeros(len(t))
    for _ in range(60):
        place_wrap(crackle, click(0.003, 3500.0), rng.uniform(0, s), rng.uniform(0.02, 0.08))
    write("roll_grass", swish * wobble + rumble + crackle, -4, loop=True)


def roll_wood():
    # Rolling over boards (bridges, ramps): hollow knocks.
    s = 2.0
    t = t_axis(s)
    base = shape(noise(s), band(80, 500)) * 0.6
    knock = np.zeros(len(t))
    for i in range(8):
        n = int(0.08 * RATE)
        tt = np.arange(n) / RATE
        k = np.sin(2 * np.pi * 180 * tt) * np.exp(-tt / 0.02) + 0.3 * rng.standard_normal(n) * np.exp(-tt / 0.005)
        place_wrap(knock, k, i * s / 8 + rng.uniform(0, 0.02), 0.5)
    write("roll_wood", base + knock, -5, loop=True)


def freewheel():
    # The tick-tick-tick of the back hub while coasting. At pitch 1 this is
    # about 4 m/s; the game speeds it up and slows it down with the bike.
    s = 2.0
    buf = np.zeros(int(s * RATE))
    rate = 22  # ticks per second
    for i in range(int(s * rate)):
        c = click(0.005, 5200.0, body=2600.0)
        place_wrap(buf, c, i / rate + rng.uniform(-0.002, 0.002), rng.uniform(0.75, 1.0))
    write("freewheel", buf, -6, loop=True)


def chain():
    # Pedaling: a soft chain whir with a gentle double click per crank turn.
    s = 2.0
    t = t_axis(s)
    whir = shape(noise(s), peak(1700, 500)) * 0.25
    pulse = 0.65 + 0.35 * np.sin(2 * np.pi * 2 * t) ** 2
    clicks = np.zeros(len(t))
    for i in range(4):
        place_wrap(clicks, click(0.006, 3000.0, body=900.0), i * 0.5, 0.6)
        place_wrap(clicks, click(0.005, 3500.0), i * 0.5 + 0.25, 0.35)
    write("chain", whir * pulse + clicks, -8, loop=True)


def skid():
    # Back tire sliding: a breathy "shhhh" with a soft rubbery hum, not a screech.
    s = 1.5
    t = t_axis(s)
    hiss = shape(noise(s), band(700, 2600, 1.5))
    hum = shape(noise(s), peak(420, 60)) * 0.8
    gravel = np.zeros(len(t))
    for _ in range(40):
        place_wrap(gravel, click(0.003, 3000.0), rng.uniform(0, s), rng.uniform(0.05, 0.25))
    write("skid", hiss + hum + gravel, -6, loop=True)


def shift():
    # Changing gear: the shifter's click, then the chain dropping onto the
    # next cog.
    buf = np.zeros(int(0.22 * RATE))
    place(buf, click(0.008, 3200.0, body=1500.0), 0.0, 1.0)
    place(buf, click(0.007, 2400.0, body=850.0), 0.07, 0.8)
    place(buf, click(0.004, 4200.0), 0.11, 0.35)
    write("shift", buf, -6)


def hop():
    # A quick little "fwip" as the bike pops up.
    s = 0.28
    n = int(s * RATE)
    t = np.arange(n) / RATE
    air = shape(noise(s), band(500, 4000)) * env_ad(n, 0.05, 0.06, 2.0)
    f = 380 + 900 * (t / s)
    up = tone(f) * env_ad(n, 0.01, 0.06) * 0.25
    write("hop", air + up, -9)


def land():
    # Tires thump down and the chain rattles a bit.
    s = 0.5
    n = int(s * RATE)
    t = np.arange(n) / RATE
    thump = np.sin(2 * np.pi * (70 + 60 * np.exp(-t / 0.03)) * t) * np.exp(-t / 0.07)
    smack = shape(noise(s), band(150, 1200)) * env_ad(n, 0.001, 0.03)
    rattle = np.zeros(n)
    for i in range(7):
        place(rattle, click(0.004, 4200.0), 0.02 + i * 0.022 + rng.uniform(0, 0.01), 0.5 * (0.75 ** i))
    write("land", thump + 0.6 * smack + rattle, -4)


def crash():
    # A cartoony tumble: a soft bonk, the bike clattering down, a "boing"
    # and a little twinkle for the stars. No harsh metal.
    s = 1.6
    n = int(s * RATE)
    buf = np.zeros(n)
    m = int(0.25 * RATE)
    tt = np.arange(m) / RATE
    bonk = np.sin(2 * np.pi * (220 * np.exp(-tt / 0.08) + 90) * tt) * np.exp(-tt / 0.06)
    place(buf, bonk, 0.0, 1.0)
    place(buf, shape(noise(0.25), band(100, 900)) * env_ad(m, 0.001, 0.04), 0.0, 0.6)
    for i in range(9):
        c = click(0.007, rng.uniform(2500, 4500), body=rng.uniform(500, 900))
        place(buf, c, 0.12 + i * 0.045 + rng.uniform(0, 0.02), 0.6 * (0.85 ** i))
    m = int(0.25 * RATE)
    tt = np.arange(m) / RATE
    thud = np.sin(2 * np.pi * 80 * tt) * np.exp(-tt / 0.06)
    place(buf, thud, 0.32, 0.6)
    # boing: a springy wobble falling in pitch
    m = int(0.6 * RATE)
    tt = np.arange(m) / RATE
    f = 520 * np.exp(-tt / 0.5) + 160 + 40 * np.sin(2 * np.pi * 14 * tt) * np.exp(-tt / 0.3)
    place(buf, tone(f) * env_ad(m, 0.005, 0.2), 0.2, 0.35)
    # twinkle: three little bell notes
    for i, note in enumerate([1568, 2093, 2637]):
        m = int(0.5 * RATE)
        tt = np.arange(m) / RATE
        bell = (np.sin(2 * np.pi * note * tt) + 0.3 * np.sin(2 * np.pi * note * 2.76 * tt)) * np.exp(-tt / 0.15)
        place(buf, bell, 0.75 + i * 0.09, 0.18)
    write("crash", buf, -3)


def bell():
    # A classic "ding-ding" bike bell.
    s = 1.3
    n = int(s * RATE)
    buf = np.zeros(n)
    for at in (0.0, 0.18):
        m = int(1.1 * RATE)
        tt = np.arange(m) / RATE
        f0 = 2350
        ring = (np.sin(2 * np.pi * f0 * tt) * np.exp(-tt / 0.45)
                + 0.45 * np.sin(2 * np.pi * f0 * 1.51 * tt) * np.exp(-tt / 0.25)
                + 0.25 * np.sin(2 * np.pi * f0 * 2.33 * tt) * np.exp(-tt / 0.12)
                + 0.15 * np.sin(2 * np.pi * (f0 + 7) * tt) * np.exp(-tt / 0.45))
        ring *= env_ad(m, 0.001, 10.0)
        ping = click(0.004, 6000.0)
        place(buf, ring, at, 1.0)
        place(buf, ping, at, 0.4)
    write("bell", buf, -6)


# ------------------------------------------------------------------ leaves

def leaves(i):
    # Crunchy dry leaves bursting up: lots of tiny crackles in a soft rush.
    s = 0.9
    n = int(s * RATE)
    t = np.arange(n) / RATE
    rush_env = env_ad(n, 0.03, 0.18 + 0.05 * i)
    rush = shape(noise(s), band(1500, 7000)) * rush_env * 0.5
    crackle = np.zeros(n)
    count = 140 + 30 * i
    for _ in range(count):
        at = abs(rng.normal(0.08, 0.18))
        g = np.exp(-at / 0.25) * rng.uniform(0.2, 1.0)
        place(crackle, click(rng.uniform(0.002, 0.006), rng.uniform(2500, 6500)), at, g)
    write("leaves_%d" % (i + 1), rush + crackle, -5)


# ------------------------------------------------------------------ outdoors

def wind():
    # Soft breeze that swells and settles.
    s = 8.0
    t = t_axis(s)
    low = shape(noise(s), band(80, 500))
    high = shape(noise(s), peak(900, 350)) * 0.35
    swell = 0.55 + 0.25 * np.sin(2 * np.pi * t / s) + 0.2 * np.sin(2 * np.pi * 3 * t / s + 1.0)
    gust = 0.5 + 0.5 * np.sin(2 * np.pi * 2 * t / s + 2.0)
    write("wind", low * swell + high * gust * swell, -8, loop=True)


def crickets():
    # A few crickets chirping at night, each at its own pitch and pace.
    s = 6.0
    buf = np.zeros(int(s * RATE))
    for c, (freq, every, pulses, gain) in enumerate([
            (4300, 0.75, 3, 1.0), (4700, 0.6, 2, 0.6), (3950, 1.0, 4, 0.45), (5100, 0.5, 2, 0.3)]):
        start = rng.uniform(0, every)
        k = 0
        while start + k * every < s:
            for p in range(pulses):
                m = int(0.022 * RATE)
                tt = np.arange(m) / RATE
                pulse = np.sin(2 * np.pi * freq * tt) * np.sin(np.pi * tt / tt[-1]) ** 2
                place_wrap(buf, pulse, start + k * every + p * 0.04, gain)
            k += 1
    # very soft night air under them
    buf += shape(noise(s), band(100, 600)) * 0.03
    write("crickets", buf, -10, loop=True)


def bird(kind, idx):
    if kind == "whistle":
        # Two clear whistled notes, the second lower ("fee-bee").
        s = 0.9
        n = int(s * RATE)
        buf = np.zeros(n)
        for at, f0, f1, d in ((0.0, 3900, 3800, 0.3), (0.38, 3300, 3200, 0.35)):
            m = int(d * RATE)
            tt = np.arange(m) / RATE
            f = np.linspace(f0, f1, m) + 30 * np.sin(2 * np.pi * 30 * tt)
            place(buf, tone(f) * np.sin(np.pi * tt / d) ** 0.6, at, 1.0)
    elif kind == "trill":
        # A quick run of little chirps.
        s = 0.9
        n = int(s * RATE)
        buf = np.zeros(n)
        for i in range(10):
            m = int(0.045 * RATE)
            tt = np.arange(m) / RATE
            f = 4800 - 2200 * tt / tt[-1]
            place(buf, tone(f) * np.sin(np.pi * tt / tt[-1]), i * 0.065, 1.0 - i * 0.05)
    elif kind == "chirp":
        # A couple of sparrow-like "chip" notes.
        s = 0.6
        n = int(s * RATE)
        buf = np.zeros(n)
        for i in range(3):
            m = int(0.07 * RATE)
            tt = np.arange(m) / RATE
            f = 3000 + 2500 * np.sin(np.pi * tt / tt[-1])
            place(buf, tone(f) * np.sin(np.pi * tt / tt[-1]) ** 2, i * 0.15 + rng.uniform(0, 0.03), 1.0)
    else:  # "coo": a mourning dove far away
        s = 1.8
        n = int(s * RATE)
        buf = np.zeros(n)
        for at, d, f0, f1 in ((0.0, 0.45, 560, 620), (0.55, 0.3, 520, 500), (0.95, 0.3, 500, 480), (1.35, 0.3, 490, 470)):
            m = int(d * RATE)
            tt = np.arange(m) / RATE
            f = np.linspace(f0, f1, m)
            v = tone(f) + 0.3 * tone(f * 2)
            place(buf, v * np.sin(np.pi * tt / d) ** 1.5, at, 1.0)
    write("bird_%d" % idx, buf, -14)


def bark(name, far):
    # "Woof woof": a short, rounded bark. far=True dulls it like a dog down the street.
    s = 0.9
    n = int(s * RATE)
    buf = np.zeros(n)
    for at, f0 in ((0.0, 420), (0.32, 390)):
        m = int(0.2 * RATE)
        tt = np.arange(m) / RATE
        f = f0 * (1.0 + 0.35 * np.exp(-tt / 0.03)) * (1.0 - 0.25 * tt / 0.2)
        ph = 2 * np.pi * np.cumsum(f) / RATE
        voice = sum(np.sin(k * ph) / k for k in range(1, 9))
        # a mouth shape (formants) makes it sound like a "wuf", not a beep
        voice = np.pad(voice, (0, m))
        voice = shape(voice, lambda fr: peak(600, 250)(fr) + 0.6 * peak(1300, 400)(fr) + 0.2 * peak(2600, 600)(fr))[:m]
        breath = shape(noise(0.2), band(400, 3000)) * 0.15
        e = env_ad(m, 0.008, 0.06)
        place(buf, (voice + breath) * e, at, 1.0)
    if far:
        buf = shape(buf, band(120, 1300))
    write(name, buf, -12 if far else -6)


def owl():
    # A gentle "hoo, hoo-hoo" for the night.
    s = 1.6
    n = int(s * RATE)
    buf = np.zeros(n)
    for at, d in ((0.0, 0.35), (0.6, 0.18), (0.85, 0.4)):
        m = int(d * RATE)
        tt = np.arange(m) / RATE
        f = 380 + 25 * np.sin(np.pi * tt / d)
        v = tone(f) + 0.15 * tone(f * 2) + 0.05 * shape(noise(d), band(300, 900))
        place(buf, v * np.sin(np.pi * tt / d) ** 1.2, at, 1.0)
    write("owl", buf, -12)

# ------------------------------------------------------------------ cars

def car_engine():
    # A small car rolling by: a low engine hum (firing pulses at 40 Hz plus
    # harmonics) and soft tire roar. The game raises the pitch with speed.
    s = 2.0
    t = t_axis(s)
    f0 = 40.0  # a whole number of cycles in 2 s, so it loops cleanly
    ph = 2 * np.pi * f0 * t
    hum = sum(np.sin(k * ph + k * 0.7) / k ** 1.1 for k in range(1, 14))
    # Firing pulses wobble a little (a whole number of wobbles per loop too).
    hum *= 1.0 + 0.25 * np.sin(2 * np.pi * 3.0 * t)
    hum = shape(hum, band(30, 700))
    roar = shape(noise(s), band(150, 1400)) * 0.35
    write("car_engine", hum + roar, -6, loop=True)


def car_horn():
    # "Beep beep!": a friendly two-note horn.
    s = 0.75
    buf = np.zeros(int(s * RATE))
    for at in (0.0, 0.32):
        d = 0.2
        m = int(d * RATE)
        tt = np.arange(m) / RATE
        v = np.zeros(m)
        for f in (415.0, 523.0):
            ph = 2 * np.pi * f * tt
            v += sum(np.sin(k * ph) / k for k in range(1, 12, 2))  # square-ish
        v = shape(np.pad(v, (0, m)), band(300, 3500))[:m]
        e = np.clip(tt / 0.01, 0, 1) * np.clip((d - tt) / 0.03, 0, 1)
        place(buf, v * e, at)
    write("car_horn", buf, -8)


def _resonate(x, freqs, bws):
    """Run x through one formant (a two-pole resonator) whose frequency and
    bandwidth change over time (arrays, Hz)."""
    T = 1.0 / RATE
    c = -np.exp(-2 * np.pi * bws * T)
    b = 2 * np.exp(-np.pi * bws * T) * np.cos(2 * np.pi * freqs * T)
    a = 1.0 - b - c
    y = np.zeros(len(x))
    y1 = y2 = 0.0
    for i in range(len(x)):
        v = a[i] * x[i] + b[i] * y1 + c[i] * y2
        y[i] = v
        y2, y1 = y1, v
    return y


def _glide(t, points):
    """A curve through (time, value) points."""
    ts, vs = zip(*points)
    return np.interp(t, ts, vs)


def shout_car(name, pitch, formant_scale, length=0.62):
    # Someone shouting "CAR!": a "k" click, then "aaa" sliding into "r".
    # Made by a tiny formant voice: buzzing vocal cords (a pitch with lots
    # of harmonics) shaped by the mouth (four resonances that move from
    # "ah" to "r").
    n = int(length * RATE)
    t = np.arange(n) / RATE
    end = length
    # Pitch: jumps up for the shout, then falls off.
    f0 = pitch * _glide(t, [(0, 0.92), (0.12, 1.12), (0.3, 1.06), (end - 0.1, 0.88), (end, 0.8)])
    f0 *= 1.0 + 0.012 * np.sin(2 * np.pi * 5.5 * t) + 0.006 * np.cumsum(rng.standard_normal(n)) / np.sqrt(n)
    ph = 2 * np.pi * np.cumsum(f0) / RATE
    k_max = int(5500 / pitch)
    voice = sum(np.sin(k * ph) / k ** 0.9 for k in range(1, k_max + 1))  # loud voice: bright buzz
    voice_on = _glide(t, [(0, 0), (0.065, 0), (0.09, 1), (end - 0.16, 1), (end, 0)])
    breath = shape(noise(length), band(500, 6000)) * _glide(t, [(0, 0), (0.03, 0), (0.04, 0.6), (0.09, 0.25), (end, 0.08)])
    src = voice * voice_on * 0.3 + breath
    # The mouth: "ah" (wide open) gliding to "r" near the end.
    r_at = end - 0.22
    sc = formant_scale
    f1 = sc * _glide(t, [(0, 980), (r_at, 1000), (end, 620)])
    f2 = sc * _glide(t, [(0, 1650), (0.1, 1380), (r_at, 1350), (end, 1250)])
    f3 = sc * _glide(t, [(0, 3100), (r_at, 3150), (end, 2050)])
    f4 = sc * np.full(n, 4300.0)
    y = np.zeros(n)
    for f, bw, g in ((f1, 110, 1.0), (f2, 120, 0.8), (f3, 170, 0.45), (f4, 250, 0.25)):
        y += g * _resonate(src, f, np.full(n, bw * sc))
    # The "k": a short click of noise right at the start.
    k_len = int(0.03 * RATE)
    burst = shape(noise(0.03), band(1800, 4200)) * env_ad(k_len, 0.002, 0.008)
    y[:k_len] += burst * np.max(np.abs(y)) * 2.5 / max(np.max(np.abs(burst)), 1e-9)
    write(name, y, -3)


def car_sounds():
    car_engine()
    car_horn()
    shout_car("shout_car_kid1", 400.0, 1.0)     # a girl
    shout_car("shout_car_kid2", 320.0, 0.93)    # a boy
    shout_car("shout_car_adult", 185.0, 0.74)   # a grown-up


# ------------------------------------------------------------------ menus

def ui_note(freqs, step, length, decay):
    n = int((step * (len(freqs) - 1) + length) * RATE)
    buf = np.zeros(n)
    for i, f in enumerate(freqs):
        m = int(length * RATE)
        tt = np.arange(m) / RATE
        # marimba-ish: fundamental plus a soft 4th harmonic, quick decay
        v = (np.sin(2 * np.pi * f * tt) + 0.25 * np.sin(2 * np.pi * f * 4 * tt) * np.exp(-tt / 0.02))
        place(buf, v * env_ad(m, 0.002, decay), i * step, 1.0)
    return buf


def ui_sounds():
    write("ui_move", ui_note([1320], 0, 0.08, 0.025), -16)
    write("ui_select", ui_note([784, 1175], 0.07, 0.22, 0.07), -10)
    write("ui_back", ui_note([988, 659], 0.07, 0.22, 0.07), -11)
    write("ui_toggle", ui_note([1047], 0, 0.12, 0.04), -13)
    write("ui_ride", ui_note([523, 659, 784, 1047], 0.08, 0.4, 0.12), -8)
    write("ui_pause", ui_note([880, 698], 0.06, 0.2, 0.06), -13)


# ------------------------------------------------------------------ neighborhood life

def music_box(freq, length=1.1):
    """One plucked music box note."""
    n = int(length * RATE)
    tt = np.arange(n) / RATE
    v = (np.sin(2 * np.pi * freq * tt) * np.exp(-tt / 0.32)
         + 0.45 * np.sin(2 * np.pi * freq * 3.0 * tt) * np.exp(-tt / 0.12)
         + 0.2 * np.sin(2 * np.pi * freq * 5.4 * tt) * np.exp(-tt / 0.05))
    return v * np.clip(tt / 0.002, 0, 1)


def ice_cream_jingle():
    # The ice cream truck's tune: our own little music box waltz. Notes are
    # half steps from middle C (None is a rest), one per beat.
    beat = 0.27
    tune = [7, 12, 16, 19, None, 16, 17, 14, 11, 12, None, 7,
            9, 12, 17, 21, None, 17, 19, 16, 12, 14, None, None,
            7, 12, 16, 19, None, 16, 21, 17, 14, 19, None, 16,
            17, 14, 11, 14, 16, 14, 12, None, 19, 24, None, None]
    bass = [0, 0, 7, 0, 5, 5, 7, 0, 0, 0, 5, 7, 7, 7, 0, 0]
    s = beat * len(tune)
    buf = np.zeros(int(s * RATE))
    c5 = 523.25
    for i, k in enumerate(tune):
        if k is not None:
            place_wrap(buf, music_box(c5 * 2 ** (k / 12.0)), i * beat, 1.0)
    for i, k in enumerate(bass):
        root = c5 / 2 * 2 ** (k / 12.0)
        place_wrap(buf, music_box(root), i * 3 * beat, 0.7)
        for j in (1, 2):
            place_wrap(buf, music_box(root * 2 ** (4 / 12.0), 0.5), (i * 3 + j) * beat, 0.28)
            place_wrap(buf, music_box(root * 2 ** (7 / 12.0), 0.5), (i * 3 + j) * beat, 0.28)
    # Out of a tinny speaker on the roof
    write("ice_cream_jingle", shape(buf, band(380, 5200)), -5, loop=True)


def wind_chime(i):
    # A few metal tubes touching: notes of a friendly five-note scale.
    s = 2.6
    buf = np.zeros(int(s * RATE))
    scale = [1046.5, 1174.7, 1318.5, 1568.0, 1760.0]
    at = 0.0
    for _ in range(4 + i):
        f = scale[rng.integers(len(scale))]
        n = int(1.6 * RATE)
        tt = np.arange(n) / RATE
        v = np.sin(2 * np.pi * f * tt) * np.exp(-tt / 0.5) + 0.35 * np.sin(2 * np.pi * f * 2.76 * tt) * np.exp(-tt / 0.18)
        place(buf, v * np.clip(tt / 0.002, 0, 1), at, rng.uniform(0.4, 1.0))
        at += rng.uniform(0.08, 0.32)
    write("chime_%d" % (i + 1), fade(buf, 0.0, 0.4), -14)


def sprinkler():
    # "Tch tch tch tch": pulses of spray over a soft hiss. 8 pulses a loop.
    s = 1.6
    hiss = shape(noise(s), band(2500, 9000))
    t = t_axis(s)
    pulse = np.exp(-((t * 5.0) % 1.0) * 5.0)
    write("sprinkler", hiss * (0.18 + pulse) + shape(noise(s), band(400, 1500)) * 0.1, -12, loop=True)


def flutter():
    # A few birds taking off: quick wing beats that fade away.
    s = 0.9
    t = t_axis(s)
    beats = np.clip(np.sin(2 * np.pi * np.cumsum(17 - 4 * t) / RATE), 0, 1) ** 2
    y = shape(noise(s), band(350, 2600)) * beats * np.exp(-t / 0.35) * np.clip(t / 0.02, 0, 1)
    write("flutter", y, -10)


def splash():
    s = 0.7
    n = int(s * RATE)
    y = shape(noise(s), band(500, 7000)) * env_ad(n, 0.02, 0.13)
    for _ in range(14):  # drops falling back
        at = rng.uniform(0.08, 0.5)
        m = int(0.05 * RATE)
        f = np.linspace(rng.uniform(700, 1400), rng.uniform(1500, 2600), m)
        place(y, tone(f) * env_ad(m, 0.002, 0.012), at, rng.uniform(0.05, 0.2) * np.max(np.abs(y)))
    write("splash", y, -8)


def rain():
    # Steady soft rain: a wash of noise plus lots of tiny drops.
    s = 4.0
    y = shape(noise(s), band(900, 7500)) * 0.22 + shape(noise(s), band(150, 700)) * 0.12
    for _ in range(700):
        m = int(0.02 * RATE)
        f = rng.uniform(1200, 4500)
        d = np.sin(2 * np.pi * f * np.arange(m) / RATE) * env_ad(m, 0.0008, 0.004)
        place_wrap(y, d, rng.uniform(0, s), rng.uniform(0.05, 0.5))
    write("rain", y, -12, loop=True)


def trash_dump():
    # The garbage truck empties a bin: a whine, a clunk and a tumble.
    s = 1.8
    n = int(s * RATE)
    t = np.arange(n) / RATE
    whine = tone(170 + 90 * np.clip(t / 0.7, 0, 1)) * np.exp(-((t - 0.45) / 0.35) ** 2) * 0.25
    y = whine + shape(whine ** 3, band(300, 2000))
    for at, g in ((0.75, 1.0), (0.86, 0.6), (1.0, 0.7), (1.08, 0.4), (1.25, 0.45)):
        m = int(0.22 * RATE)
        hit = shape(noise(0.22), band(120, 1500)) * env_ad(m, 0.002, 0.05)
        place(y, hit / np.max(np.abs(hit)), at, 0.5 * g)
    write("trash_dump", y, -9)


def yum():
    # Two happy notes for getting an ice cream cone.
    write("yum", ui_note([784, 988, 1319, 1568], 0.09, 0.5, 0.16), -8)


def quest_sounds():
    # Jobs: somebody has one for you, a thing changes hands, and all done.
    write("job_start", ui_note([523, 659, 784], 0.1, 0.45, 0.14), -8)
    write("job_hand_over", ui_note([659, 988], 0.1, 0.4, 0.13), -8)
    write("job_done", ui_note([523, 659, 784, 1047, 784, 1047, 1319], 0.12, 0.8, 0.24), -7)


def life_sounds():
    ice_cream_jingle()
    for i in range(3):
        wind_chime(i)
    sprinkler()
    flutter()
    splash()
    rain()
    trash_dump()
    yum()


def main():
    os.makedirs(OUT, exist_ok=True)
    roll_asphalt()
    roll_grass()
    roll_wood()
    freewheel()
    chain()
    skid()
    hop()
    land()
    crash()
    bell()
    for i in range(3):
        leaves(i)
    wind()
    crickets()
    for i, kind in enumerate(["whistle", "trill", "chirp", "coo"]):
        bird(kind, i + 1)
    bark("dog_far", True)
    bark("dog_woof", False)
    owl()
    ui_sounds()
    car_sounds()
    shift()
    quest_sounds()
    life_sounds()  # last, so the sounds above come out the same as before


if __name__ == "__main__":
    sys.exit(main())
