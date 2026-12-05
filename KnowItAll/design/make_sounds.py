"""Synthesizes Know-It-All's UI sounds (original, no samples).

Run: python3 KnowItAll/design/make_sounds.py
Writes 16-bit mono 44.1 kHz WAVs to KnowItAll/KnowItAll/Sounds. Needs numpy.
Every sound is short and soft-attacked so it never clicks, and peaks well below full scale.
See DESIGN.md, "Sound", for when each one plays.
"""
import os, wave
import numpy as np

SR = 44100
rng = np.random.default_rng(7)  # fixed seed: the shimmer is the same every run

def t(sec):
    return np.arange(int(SR * sec)) / SR

def env(n, attack=0.004, decay=0.25):
    """Fast linear attack, exponential decay. `decay` is the time to fall to ~1/e."""
    x = np.arange(n) / SR
    a = np.clip(x / attack, 0, 1)
    return a * np.exp(-x / decay)

def bell(freq, dur, decay, partials=((1, 1.0), (2.0, 0.35), (3.0, 0.12), (4.2, 0.05)), attack=0.004):
    """A soft bell or marimba-like tone: a few partials, upper ones dying faster."""
    x = t(dur)
    out = np.zeros_like(x)
    for ratio, amp in partials:
        out += amp * np.sin(2 * np.pi * freq * ratio * x) * np.exp(-x / (decay / ratio ** 0.7))
    return fade_tail(out * np.clip(x / attack, 0, 1))

def fade_tail(x, sec=0.03):
    """Every note ends on a short fade, so a note cut short never clicks."""
    n = min(len(x), int(sec * SR))
    x = x.copy()
    x[-n:] *= np.cos(np.linspace(0, np.pi / 2, n)) ** 2
    return x

def place(track, sound, at):
    i = int(at * SR)
    end = min(len(track), i + len(sound))
    track[i:end] += sound[: end - i]

def finish(x, peak):
    # Tiny fade-out so the tail never ends on a click, then normalize.
    fade = min(len(x), int(0.02 * SR))
    x[-fade:] *= np.linspace(1, 0, fade)
    return x / np.max(np.abs(x)) * peak

def tap():
    x = t(0.09)
    f = 520 * np.exp(-x / 0.05) + 360 * (1 - np.exp(-x / 0.05))   # quick pitch drop: a soft "pop"
    phase = 2 * np.pi * np.cumsum(f) / SR
    return finish(np.sin(phase) * env(len(x), 0.002, 0.03), 0.35)

def select():
    x = t(0.05)
    s = np.sin(2 * np.pi * 1800 * x) * 0.6 + np.sin(2 * np.pi * 900 * x) * 0.4
    return finish(s * env(len(x), 0.001, 0.012), 0.22)

def correct():
    out = np.zeros(int(SR * 0.7))
    place(out, bell(1046.50, 0.6, 0.14), 0.0)    # C6
    place(out, bell(1567.98, 0.6, 0.28), 0.085)  # G6, a fifth up: bright and resolved
    return finish(out, 0.5)

def wrong():
    out = np.zeros(int(SR * 0.55))
    soft = ((1, 1.0), (2.0, 0.15))
    place(out, bell(220.00, 0.42, 0.1, soft, attack=0.012), 0.0)   # A3
    place(out, bell(174.61, 0.45, 0.18, soft, attack=0.012), 0.11)  # F3, falling: "not quite", not "error"
    return finish(out, 0.45)

def combo():
    notes = [783.99, 987.77, 1174.66, 1567.98]   # G5 B5 D6 G6
    out = np.zeros(int(SR * 0.75))
    for i, f in enumerate(notes):
        place(out, bell(f, 0.5, 0.16 + 0.04 * i), 0.055 * i)
    return finish(out, 0.5)

def reveal():
    out = np.zeros(int(SR * 0.45))
    place(out, bell(1760.0, 0.4, 0.12), 0.0)     # A6
    place(out, bell(2637.02, 0.35, 0.08) * 0.5, 0.03)  # E7 glint
    return finish(out, 0.32)

def coin():
    x1, x2 = t(0.07), t(0.4)
    def squareish(f, x):
        return np.sin(2*np.pi*f*x) + 0.3*np.sin(2*np.pi*3*f*x) + 0.12*np.sin(2*np.pi*5*f*x)
    a = fade_tail(squareish(987.77, x1) * env(len(x1), 0.002, 0.2), 0.02)    # B5
    b = fade_tail(squareish(1318.51, x2) * env(len(x2), 0.002, 0.12))      # E6
    out = np.zeros(int(SR * 0.5))
    place(out, a, 0.0)
    place(out, b, 0.065)
    return finish(out, 0.33)

def reward():
    out = np.zeros(int(SR * 1.9))
    arp = [523.25, 659.25, 783.99, 1046.50]      # C5 E5 G5 C6
    for i, f in enumerate(arp):
        place(out, bell(f, 0.6, 0.2), 0.09 * i)
    # Held chord with a gentle vibrato.
    x = t(1.5)
    vib = 1 + 0.004 * np.sin(2 * np.pi * 5.5 * x)
    chord = sum(np.sin(2 * np.pi * f * vib * x) * a for f, a in
                [(523.25, 0.5), (659.25, 0.4), (783.99, 0.4), (1046.5, 0.3)])
    place(out, fade_tail(chord * env(len(x), 0.05, 0.45), 0.1), 0.36)
    # Shimmer: quiet high pentatonic glints.
    penta = [2093.0, 2349.3, 2637.0, 3136.0, 3520.0]
    for k in range(9):
        place(out, bell(rng.choice(penta), 0.3, 0.07) * 0.18, 0.4 + 0.07 * k + rng.uniform(0, 0.03))
    return finish(out, 0.55)

SOUNDS = {"tap": tap, "select": select, "correct": correct, "wrong": wrong, "combo": combo,
          "reveal": reveal, "coin": coin, "reward": reward}

def write(path, x):
    data = (np.clip(x, -1, 1) * 32767).astype("<i2").tobytes()
    with wave.open(path, "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes(data)

if __name__ == "__main__":
    here = os.path.dirname(os.path.abspath(__file__))
    out = os.path.normpath(os.path.join(here, "..", "KnowItAll", "Sounds"))
    os.makedirs(out, exist_ok=True)
    for name, make in SOUNDS.items():
        x = make()
        write(os.path.join(out, name + ".wav"), x)
        print(f"{name:8s} {len(x)/SR:5.2f}s peak {20*np.log10(np.max(np.abs(x))):6.1f} dBFS")
