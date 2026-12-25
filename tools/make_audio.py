#!/usr/bin/env python3
"""Builds every sound in the audio folder from scratch. Needs only Python and ffmpeg.
The shouts also need espeak-ng; without it the existing files are kept.

Run from the project folder: python3 tools/make_audio.py
The music is a medley of traditional carols, all of them in the public domain.
"""
import array
import math
import os
import random
import shutil
import subprocess
import wave

RATE = 44100
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "audio")
random.seed(24)


def silence(seconds):
    return array.array("d", bytes(8 * int(RATE * seconds)))


def add(target, samples, at=0.0, gain=1.0, wrap=False):
    start = int(at * RATE)
    for i, value in enumerate(samples):
        j = start + i
        if wrap:
            j %= len(target)
        elif j >= len(target):
            break
        target[j] += value * gain


def sweep(start_hz, end_hz, seconds, decay, partials=((1, 1.0),), attack=0.003):
    """A tone gliding between two pitches. decay: seconds until it has faded to 37 %."""
    out = silence(seconds)
    phase = 0.0
    for i in range(len(out)):
        t = i / RATE
        phase += 2 * math.pi * (start_hz + (end_hz - start_hz) * t / seconds) / RATE
        level = min(1.0, t / attack) * math.exp(-t / decay) * min(1.0, (seconds - t) / 0.01)
        out[i] = level * sum(gain * math.sin(phase * n) for n, gain in partials)
    return out


def noise(seconds, decay, cutoff_hz):
    """Noise without the harsh upper range."""
    out = silence(seconds)
    k = 1 - math.exp(-2 * math.pi * cutoff_hz / RATE)
    a = b = 0.0
    for i in range(len(out)):
        t = i / RATE
        a += k * (random.uniform(-1, 1) - a)
        b += k * (a - b)
        out[i] = b * min(1.0, t / 0.002) * math.exp(-t / decay) * min(1.0, (seconds - t) / 0.01)
    peak = max(map(abs, out))
    return array.array("d", (x / peak for x in out))


def bell(hz, seconds=1.6):
    """A music box note: the higher partials fade first."""
    out = silence(seconds)
    for n, gain, decay in ((1, 1.0, 0.55), (2, 0.35, 0.3), (3, 0.12, 0.18), (5.4, 0.06, 0.05)):
        for i in range(len(out)):
            t = i / RATE
            out[i] += gain * math.exp(-t / decay) * math.sin(2 * math.pi * hz * n * t)
    for i in range(int(0.002 * RATE)):
        out[i] *= i / (0.002 * RATE)
    for i in range(int(0.05 * RATE)):
        out[-1 - i] *= i / (0.05 * RATE)
    return out


def write(name, samples, peak_db):
    gain = 10 ** (peak_db / 20) * 32767 / max(map(abs, samples))
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as file:
        file.setnchannels(1)
        file.setsampwidth(2)
        file.setframerate(RATE)
        file.writeframes(array.array("h", (int(x * gain) for x in samples)).tobytes())


def pitch(name):
    """'Bb4' -> Hz"""
    steps = {"C": -9, "D": -7, "E": -5, "F": -4, "G": -2, "A": 0, "B": 2}
    flat = name[1] == "b"
    return 440.0 * 2 ** ((steps[name[0]] - flat) / 12 + int(name[-1]) - 4)


def make_effects():
    horn = ((1, 1.0), (2, 0.5), (3, 0.35), (4, 0.15))
    out = silence(0.3)
    add(out, sweep(660, 660, 0.1, 0.2, horn))
    add(out, sweep(880, 880, 0.14, 0.2, horn), 0.13)
    write("warning", out, -16)

    out = silence(0.6)
    for hz in (155.6, 196.0, 233.1):
        add(out, sweep(hz, hz * 0.985, 0.55, 0.9, horn, 0.03))
    write("warning_truck", out, -13)

    out = silence(0.3)
    add(out, sweep(95, 42, 0.28, 0.09))
    add(out, noise(0.1, 0.025, 900), gain=0.5)
    write("plant", out, -10)

    out = silence(0.9)
    add(out, sweep(120, 38, 0.4, 0.13), gain=0.9)
    add(out, noise(0.6, 0.12, 1500), gain=1.0)
    for hz, decay in ((523, 0.16), (811, 0.13), (1187, 0.1), (1733, 0.07)):  # bent metal
        add(out, sweep(hz, hz * 0.97, 0.6, decay), gain=0.16)
    for i in range(9):  # falling bits
        hz = random.uniform(1500, 3200)
        add(out, sweep(hz, hz, 0.05, 0.012), random.uniform(0.15, 0.75), 0.14 * (1 - i / 12))
    write("crash", out, -8)

    out = silence(0.32)
    add(out, sweep(430, 240, 0.3, 0.14, ((1, 1.0), (3, 0.11))))
    write("hurt", out, -14)

    out = silence(0.36)
    for i, hz in enumerate((440, 587, 784)):
        add(out, sweep(hz, hz * 1.25, 0.1, 0.05), i * 0.1)
    write("drink", out, -14)

    out = silence(1.5)
    for i, name in enumerate(("F5", "A5", "C6", "F6")):
        add(out, bell(pitch(name), 1.1), i * 0.12)
    write("cleared", out, -13)

    out = silence(1.9)
    for i, name in enumerate(("C5", "A4", "F4", "C4")):
        add(out, bell(pitch(name), 1.2), i * 0.22)
    write("over", out, -12)


# Bass note and chord. The low F stays out of the way of a deep melody.
F, F_LOW, C7 = ("F3", ("A4", "C5")), ("F3", ("F4", "A4")), ("C3", ("G4", "Bb4"))
BB, GM = ("Bb2", ("F4", "Bb4")), ("G3", ("G4", "Bb4"))
# Seconds per count, counts per bar, counts before the first full bar, melody, chord for every bar.
# The melody is a list of (note, counts); "-" is a rest.
TUNES = {
    "O Tannenbaum": (60 / 96, 3, .5, [
        ("C5", .5),
        ("F5", .75), ("F5", .25), ("F5", 1.5), ("G5", .5),
        ("A5", .75), ("A5", .25), ("A5", 1.5), ("A5", .5),
        ("G5", .75), ("A5", .25), ("Bb5", 1), ("E5", 1),
        ("G5", 1), ("F5", 1), ("-", .5), ("C6", .5),
        ("C6", .75), ("A5", .25), ("D6", 1.5), ("C6", .5),
        ("C6", .75), ("Bb5", .25), ("Bb5", 1.5), ("Bb5", .5),
        ("Bb5", .75), ("G5", .25), ("C6", 1.5), ("Bb5", .5),
        ("Bb5", .75), ("A5", .25), ("A5", 1), ("-", .5), ("C5", .5),
        ("F5", .75), ("F5", .25), ("F5", 1.5), ("G5", .5),
        ("A5", .75), ("A5", .25), ("A5", 1.5), ("A5", .5),
        ("G5", .75), ("A5", .25), ("Bb5", 1), ("E5", 1),
        ("G5", 1), ("F5", 1), ("-", .5),
    ], [F, F, C7, F, F, C7, C7, F, F, F, C7, F]),
    "Ihr Kinderlein, kommet": (60 / 96, 2, .5, [
        ("C6", .5),
        ("C6", 1), ("A5", .5), ("C6", .5), ("C6", 1), ("A5", .5), ("C6", .5),
        ("Bb5", 1), ("G5", .5), ("Bb5", .5), ("A5", 1), ("-", .5), ("C6", .5),
        ("C6", 1), ("A5", .5), ("C6", .5), ("C6", 1), ("A5", .5), ("C6", .5),
        ("Bb5", 1), ("G5", .5), ("Bb5", .5), ("A5", 1), ("-", .5), ("A5", .5),
        ("G5", 1), ("G5", .5), ("G5", .5), ("Bb5", 1), ("Bb5", .5), ("Bb5", .5),
        ("A5", 1), ("A5", .5), ("A5", .5), ("D6", 1), ("-", .5), ("D6", .5),
        ("C6", 1), ("C6", .5), ("C6", .5), ("F6", 1), ("C6", .5), ("A5", .5),
        ("Bb5", 1), ("G5", .5), ("E5", .5), ("F5", 1.5),
    ], [F, F, C7, F, F, F, C7, F, C7, C7, F, BB, F, F, C7, F]),
    "Leise rieselt der Schnee": (60 / 132, 3, 0, [
        ("A5", 2), ("A5", 1), ("G5", 1), ("A5", 1), ("G5", 1), ("F5", 5), ("-", 1),
        ("F5", 2), ("D5", 1), ("F5", 1), ("E5", 1), ("D5", 1), ("C5", 5), ("-", 1),
        ("G5", 1), ("Gb5", 1), ("G5", 1), ("Bb5", 1), ("A5", 1), ("G5", 1), ("F5", 5), ("-", 1),
        ("G5", 1.5), ("D5", .5), ("D5", 1), ("E5", 1), ("D5", 1), ("E5", 1), ("F5", 5), ("-", 1),
    ], [F_LOW, C7, F_LOW, F_LOW, BB, BB, F_LOW, F_LOW, C7, C7, F_LOW, F_LOW, GM, C7, F_LOW, F_LOW]),
}
VERSES = 2
PAUSE = 1.2  # seconds between two tunes


def make_music():
    strikes = []  # (sample, note, gain left, gain right)
    total = 0
    for seconds, bar_length, upbeat, melody, chords in TUNES.values():
        for verse in range(VERSES):
            def strike(count, name, gain_left, gain_right):
                strikes.append((total + round(count * seconds * RATE), name, gain_left, gain_right))

            count = 0
            for name, length in melody:
                if name != "-":
                    strike(count, name, 0.42, 0.5)
                    if verse == 1:  # second time round with a sparkle an octave higher
                        strike(count, name[:-1] + str(int(name[-1]) + 1), 0.0, 0.12)
                count += length
            assert count == len(chords) * bar_length
            for bar, (bass, chord) in enumerate(chords):
                start = upbeat + bar * bar_length
                strike(start, bass, 0.34, 0.26)
                for offset in range(1, bar_length):
                    for name in chord:
                        strike(start + offset, name, 0.15, 0.1)
            total += round(count * seconds * RATE)
        total += int(PAUSE * RATE)

    left, right = silence(total / RATE), silence(total / RATE)
    bells = {name: bell(pitch(name)) for name in {strike[1] for strike in strikes}}
    for start, name, gain_left, gain_right in strikes:
        # Striking a note again damps it first. Otherwise the two can cancel each other out.
        again = min((other[0] - start) % total or total for other in strikes if other[1] == name)
        samples = bells[name][:again]
        fade = int(0.005 * RATE)
        for i in range(fade):
            samples[-1 - i] *= i / fade
        # The end rings on into the start.
        add(left, samples, start / RATE, gain_left, wrap=True)
        add(right, samples, start / RATE, gain_right, wrap=True)
    # Twice in a row through the echo, and only the second half is kept, so that the loop has no seam.
    peak = max(max(map(abs, left)), max(map(abs, right)))
    path = os.path.join(OUT, "music.tmp.wav")
    with wave.open(path, "wb") as file:
        file.setnchannels(2)
        file.setsampwidth(2)
        file.setframerate(RATE)
        frames = array.array("h", (int(x / peak * 20000) for pair in zip(left, right) for x in pair))
        file.writeframes((frames + frames).tobytes())
    seconds = len(left) / RATE
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", path, "-af",
        f"aecho=0.9:0.8:70|130|210:0.22|0.15|0.09,atrim=start={seconds}:end={2 * seconds},asetpts=PTS-STARTPTS",
        "-c:a", "libvorbis", "-q:a", "4", os.path.join(OUT, "music.ogg")], check=True)
    os.remove(path)


SHOUTS = ["Jihad!", "Death to the infidels!", "For the caliphate!", "No mercy for unbelievers!"]


def make_shouts():
    """The attackers, shouting through a loudspeaker."""
    if not shutil.which("espeak-ng"):
        print("espeak-ng not found, keeping the existing shouts")
        return
    raw = os.path.join(OUT, "shout.tmp.wav")
    for i, text in enumerate(SHOUTS):
        subprocess.run(["espeak-ng", "-v", "en-gb", "-s", "165", "-p", str(18 + i * 9), "-a", "200",
            "-w", raw, text], check=True)
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", raw, "-af",
            "silenceremove=1:0:-45dB,highpass=f=380,lowpass=f=3400,volume=14dB,asoftclip=type=tanh,"
            "aecho=0.9:0.7:90|170:0.3|0.16,loudnorm=I=-19:TP=-9:LRA=5",
            "-ar", str(RATE), "-ac", "1", "-fflags", "+bitexact", os.path.join(OUT, f"shout_{i + 1}.wav")], check=True)
    os.remove(raw)


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    make_shouts()
    make_effects()
    make_music()
