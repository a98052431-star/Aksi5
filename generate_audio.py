#!/usr/bin/env python3
"""AKAI - THE LAST SHADOW : procedural audio generator.

Every sound in the game is synthesized here from scratch (no samples, no
third-party recordings) so the project ships with 100% original, license-free
audio.  Requires: numpy, scipy, ffmpeg (for OGG Vorbis encoding).

Outputs:
  assets/music/*.ogg   seamless looping music
  assets/sfx/*.ogg     one-shot and looping sound effects
"""
import os
import subprocess
import tempfile
import wave

import numpy as np
from scipy.signal import fftconvolve, butter, lfilter, sosfilt

SR = 44100
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
MUSIC_DIR = os.path.join(ROOT, "assets", "music")
SFX_DIR = os.path.join(ROOT, "assets", "sfx")
rng = np.random.default_rng(20261223)


# ----------------------------------------------------------------- helpers
def t_axis(dur):
    return np.arange(int(SR * dur)) / SR


def env_adsr(n, a, d, s, r):
    a_n, d_n, r_n = int(a * SR), int(d * SR), int(r * SR)
    s_n = max(0, n - a_n - d_n - r_n)
    return np.concatenate([
        np.linspace(0, 1, max(a_n, 1)),
        np.linspace(1, s, max(d_n, 1)),
        np.full(s_n, s),
        np.linspace(s, 0, max(r_n, 1)),
    ])[:n]


def lowpass(x, cutoff, order=2):
    sos = butter(order, cutoff / (SR / 2), btype="low", output="sos")
    return sosfilt(sos, x)


def highpass(x, cutoff, order=2):
    sos = butter(order, cutoff / (SR / 2), btype="high", output="sos")
    return sosfilt(sos, x)


def smooth(x, ms):
    k = max(1, int(SR * ms / 1000))
    return np.convolve(x, np.ones(k) / k, mode="same")


def make_ir(dur, decay, bright=0.35):
    """Simple stereo-ish synthetic reverb impulse response."""
    n = int(SR * dur)
    t = np.arange(n) / SR
    noise = rng.standard_normal(n)
    ir = noise * np.exp(-t / decay)
    ir = lowpass(ir, 1800 + bright * 6000, 2)
    ir[: int(0.012 * SR)] *= np.linspace(0, 1, int(0.012 * SR))
    ir /= np.max(np.abs(ir)) + 1e-9
    return ir


def reverb(x, wet=0.25, dur=2.6, decay=0.9):
    ir = make_ir(dur, decay)
    w = fftconvolve(x, ir, mode="full")[: len(x) + int(SR * dur)]
    out = np.zeros_like(w)
    out[: len(x)] += x
    out += wet * w
    return out


def normalize(x, peak=0.86):
    m = np.max(np.abs(x))
    return x * (peak / m) if m > 0 else x


def write_ogg(path, stereo, quality="5"):
    """Encode float stereo array [-1,1] (n,2) to OGG Vorbis."""
    stereo = np.clip(stereo, -1, 1)
    pcm = (stereo * 32767).astype("<i2")
    tmp_wav = tempfile.mktemp(suffix=".wav")
    with wave.open(tmp_wav, "wb") as w:
        w.setnchannels(2)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(pcm.tobytes())
    os.makedirs(os.path.dirname(path), exist_ok=True)
    subprocess.run([
        "ffmpeg", "-y", "-loglevel", "error", "-i", tmp_wav,
        "-c:a", "libvorbis", "-q:a", quality, path,
    ], check=True)
    os.remove(tmp_wav)
    print("  wrote", os.path.relpath(path, ROOT), f"{os.path.getsize(path)/1024:.0f} KB")


def pan(stereo, x, p=0.0):
    """Mix mono signal x into stereo buffer at pan p in [-1,1]."""
    l = np.sqrt(0.5 * (1 - p))
    r = np.sqrt(0.5 * (1 + p))
    n = min(len(x), len(stereo) - int(0.0))
    stereo[:n, 0] += x[:n] * l
    stereo[:n, 1] += x[:n] * r


def place(stereo, x, start_sec, p=0.0):
    i = int(start_sec * SR)
    if i >= len(stereo):
        return
    n = min(len(x), len(stereo) - i)
    l = np.sqrt(0.5 * (1 - p))
    r = np.sqrt(0.5 * (1 + p))
    stereo[i:i + n, 0] += x[:n] * l
    stereo[i:i + n, 1] += x[:n] * r


# ----------------------------------------------------------------- voices
def karplus(freq, dur, bright=0.55, decay=0.996, damping=0.22):
    """Koto / shamisen style plucked string (Karplus-Strong)."""
    n = int(SR * dur)
    period = max(2, int(round(SR / freq)))
    buf = rng.uniform(-1, 1, period).astype(np.float64)
    out = np.zeros(n)
    idx = 0
    lp = 0.0
    for i in range(n):
        cur = buf[idx]
        nxt = buf[(idx + 1) % period]
        avg = (1 - damping * 0.5) * cur + damping * 0.5 * nxt
        lp = lp * (1 - 0.08) + avg * 0.08
        out[i] = cur
        buf[idx] = decay * avg
        idx = (idx + 1) % period
    # pluck transient
    tr = int(0.012 * SR)
    out[:tr] += rng.standard_normal(tr) * np.linspace(0.6, 0, tr) * 0.8
    out = lowpass(out, 900 + bright * 7000, 2)
    fade = int(0.08 * SR)
    out[-fade:] *= np.linspace(1, 0, fade)
    return out / (np.max(np.abs(out)) + 1e-9)


def shakuhachi(freq, dur, breath=1.0, vibrato=1.4):
    """Breathy bamboo-flute voice: soft tone + filtered breath + vibrato."""
    t = t_axis(dur)
    vib = 1 + (vibrato / 100) * np.sin(2 * np.pi * 5.2 * t) * np.clip((t - 0.25) / 0.6, 0, 1)
    phase = 2 * np.pi * freq * np.cumsum(vib) / SR
    tone = np.sin(phase) + 0.22 * np.sin(2 * phase) + 0.07 * np.sin(3 * phase)
    breath_noise = highpass(lowpass(rng.standard_normal(len(t)), 3200, 2), 550, 1)
    chiff = np.zeros(len(t))
    ci = int(0.09 * SR)
    chiff[:ci] = breath_noise[:ci] * np.linspace(1, 0, ci) * 0.55
    env = env_adsr(len(t), 0.18, 0.15, 0.72, 0.35)
    swell = 0.75 + 0.25 * np.sin(np.pi * np.clip(t / max(dur, 0.01), 0, 1))
    x = tone * env * swell + 0.12 * breath * breath_noise * env + chiff
    return x / (np.max(np.abs(x)) + 1e-9)


def taiko(dur=0.9, pitch=62.0, hard=1.0):
    t = t_axis(dur)
    body = np.sin(2 * np.pi * (pitch + 95 * np.exp(-t * 34)) * t) * np.exp(-t * 5.2)
    skin = lowpass(rng.standard_normal(len(t)), 2600 * hard, 2) * np.exp(-t * 30) * 0.5
    frame = np.sin(2 * np.pi * pitch * 1.52 * t) * np.exp(-t * 12) * 0.32
    x = body + skin + frame
    x[: int(0.004 * SR)] *= np.linspace(0, 1, int(0.004 * SR))
    return normalize(x, 0.95)


def bell(freq, dur=2.6, shimmer=1.0):
    t = t_axis(dur)
    x = np.zeros_like(t)
    for mult, amp, dec in [(1.0, 1.0, 2.2), (2.02, 0.45, 3.0), (2.98, 0.28, 4.1), (4.21, 0.16, 5.5)]:
        x += amp * np.sin(2 * np.pi * freq * mult * t + rng.uniform(0, 6)) * np.exp(-t * dec)
    x *= np.clip(t / 0.004, 0, 1)
    return normalize(x * 0.8, 0.85)


def drone(freq, dur, wobble=0.2):
    t = t_axis(dur)
    l = np.sin(2 * np.pi * freq * t) * 0.5
    l += np.sin(2 * np.pi * freq * 2.01 * t + 0.4) * 0.16
    l += np.sin(2 * np.pi * freq * 0.5 * t) * 0.12
    l *= 0.8 + wobble * np.sin(2 * np.pi * 0.08 * t)
    return l * (0.6 + 0.4 * np.sin(np.pi * np.clip(t / dur, 0, 1)) ** 0.6)


def wind_noise(dur, low=280, high=1500, gust=0.08):
    t = t_axis(dur)
    x = rng.standard_normal(len(t))
    x = highpass(lowpass(x, high, 2), low, 2)
    swell = 0.55 + 0.45 * np.sin(2 * np.pi * gust * t + rng.uniform(0, 6)) * np.sin(2 * np.pi * gust * 1.7 * t)
    return x * swell


# ----------------------------------------------------------------- music
IN_SCALE = [0, 1, 5, 7, 8]          # Japanese In / Miyako-bushi scale semitones
HIRAJO = [0, 2, 3, 7, 8]            # Hirajoshi scale


def note_hz(base, semis):
    return base * (2 ** (semis / 12.0))


def compose_track(name, bpm, bars, base_midi, scale, layers, seed=1):
    rng_local = np.random.default_rng(seed)
    beat = 60.0 / bpm
    bar_len = beat * 4
    total = bars * bar_len
    tail = 3.0
    stereo = np.zeros((int(SR * (total + tail)), 2))
    root = 440.0 * 2 ** ((base_midi - 69) / 12)

    for layer in layers:
        kind = layer["kind"]
        for b in range(bars):
            t0 = b * bar_len
            if kind == "drone":
                if b % 4 == 0:
                    d = drone(note_hz(root, layer.get("shift", 0)), bar_len * 4 + 0.5)
                    place(stereo, d * layer["gain"], t0, 0.0)
            elif kind == "koto":
                pat = layer["pattern"]
                for step, deg, vel in pat:
                    if step >= 16:
                        continue
                    if rng_local.random() > layer.get("prob", 0.92):
                        continue
                    deg_semi = scale[deg % len(scale)] + 12 * (deg // len(scale)) + layer.get("oct", 0)
                    f = note_hz(root, deg_semi)
                    dur = layer.get("dur", 2.2)
                    x = karplus(f, dur, bright=layer.get("bright", 0.5)) * vel * layer["gain"]
                    place(stereo, x, t0 + step * beat / 4, layer.get("pan", 0.0))
            elif kind == "flute":
                phrase = layer["phrases"][b % len(layer["phrases"])]
                for off, deg, vel, dur_b in phrase:
                    deg_semi = scale[deg % len(scale)] + 12 * (deg // len(scale)) + layer.get("oct", 0)
                    f = note_hz(root, deg_semi)
                    x = shakuhachi(f, dur_b * beat * 0.92, breath=layer.get("breath", 1.0)) * vel * layer["gain"]
                    place(stereo, x, t0 + off * beat, layer.get("pan", 0.15))
            elif kind == "taiko":
                for step, vel, pitch in layer["pattern"]:
                    if step >= 16:
                        continue
                    x = taiko(0.85, pitch) * vel * layer["gain"]
                    place(stereo, x, t0 + step * beat / 4, layer.get("pan", -0.1))
            elif kind == "bell":
                for step, deg, vel in layer.get("pattern", [(0, 4, 0.5)]):
                    if b % layer.get("every", 2) != 0:
                        continue
                    deg_semi = scale[deg % len(scale)] + 24 + layer.get("oct", 0)
                    f = note_hz(root, deg_semi)
                    place(stereo, bell(f, 3.2) * vel * layer["gain"], t0 + step * beat, layer.get("pan", 0.3))
            elif kind == "wind":
                w = wind_noise(bar_len + 0.6, 260, 1100) * layer["gain"]
                place(stereo, w, t0, 0.0)

    # reverb + gentle master
    left = reverb(stereo[:, 0], wet=0.24, dur=3.0, decay=1.1)
    right = reverb(stereo[:, 1], wet=0.24, dur=3.0, decay=1.1)
    mix = np.stack([left, right], axis=1)
    mix = lowpass(mix[:, 0], 9000, 1), lowpass(mix[:, 1], 9000, 1)
    mix = np.stack(mix, axis=1)

    # seamless loop: fold the reverb tail back onto the start
    loop_n = int(SR * total)
    out = mix[:loop_n].copy()
    tail_part = mix[loop_n:loop_n + int(SR * tail)]
    out[: len(tail_part)] += tail_part
    # micro-fade to avoid click
    f = int(0.01 * SR)
    out[:f] *= np.linspace(0, 1, f)[:, None]
    out[-f:] *= np.linspace(1, 0, f)[:, None]
    out = np.tanh(out * 1.15) * 0.82
    out = normalize(out, 0.9)
    write_ogg(os.path.join(MUSIC_DIR, name), out)


def build_music():
    print("Composing music (original procedural score)...")

    # --- MAIN MENU : solitary, contemplative, red sun over mist
    compose_track(
        "music_menu.ogg", bpm=60, bars=12, base_midi=57, scale=HIRAJO, seed=11,
        layers=[
            {"kind": "drone", "gain": 0.13, "shift": 0},
            {"kind": "wind", "gain": 0.05},
            {"kind": "flute", "gain": 0.34, "oct": 12, "breath": 1.2, "pan": 0.2,
             "phrases": [
                 [(0, 0, 0.85, 2.6), (2.5, 1, 0.8, 1.2), (3.5, 2, 0.75, 1.0)],
                 [(0, 3, 0.9, 1.6), (1.5, 2, 0.7, 0.8), (2.0, 1, 0.75, 1.6)],
                 [(0.5, 2, 0.8, 1.3), (2.0, 4, 0.9, 1.8), (3.5, 3, 0.75, 1.0)],
                 [(0, 1, 0.85, 2.0), (2.0, 0, 0.7, 1.6)],
             ]},
            {"kind": "koto", "gain": 0.3, "oct": 12, "pan": -0.25, "bright": 0.45, "prob": 0.8,
             "pattern": [(0, 0, 0.75), (2, 2, 0.5), (3, 3, 0.6), (5, 2, 0.45),
                         (6, 4, 0.55), (8, 1, 0.6), (10, 3, 0.5), (12, 2, 0.55), (14, 0, 0.5)]},
            {"kind": "bell", "gain": 0.2, "every": 4, "pattern": [(0, 3, 0.6), (8, 1, 0.35)]},
        ],
    )

    # --- EXPLORATION : flowing koto ostinato, hope inside melancholy
    compose_track(
        "music_explore.ogg", bpm=78, bars=16, base_midi=62, scale=HIRAJO, seed=22,
        layers=[
            {"kind": "drone", "gain": 0.11, "shift": -12},
            {"kind": "wind", "gain": 0.04},
            {"kind": "koto", "gain": 0.3, "oct": 0, "pan": -0.3, "bright": 0.55, "prob": 0.9, "dur": 1.6,
             "pattern": [(0, 0, 0.75), (1, 2, 0.5), (2, 1, 0.55), (3, 3, 0.5), (4, 2, 0.65),
                         (6, 4, 0.5), (7, 3, 0.45), (8, 0, 0.7), (10, 2, 0.5), (11, 1, 0.5),
                         (12, 3, 0.6), (14, 4, 0.5), (15, 2, 0.45)]},
            {"kind": "koto", "gain": 0.16, "oct": 12, "pan": 0.35, "bright": 0.7, "prob": 0.55,
             "pattern": [(2, 3, 0.4), (5, 2, 0.35), (9, 4, 0.4), (13, 1, 0.35)]},
            {"kind": "flute", "gain": 0.27, "oct": 12, "breath": 0.9, "pan": 0.1,
             "phrases": [
                 [(0, 2, 0.8, 2.2), (2.5, 3, 0.75, 1.2)],
                 [(0, 4, 0.8, 1.5), (1.5, 3, 0.7, 1.0), (3.0, 2, 0.7, 0.8)],
                 [(0, 1, 0.75, 1.8), (2.0, 2, 0.7, 1.6)],
                 [(0.5, 3, 0.8, 2.4), (3.0, 1, 0.65, 0.8)],
             ]},
            {"kind": "taiko", "gain": 0.22, "pan": 0.0,
             "pattern": [(0, 0.55, 58), (8, 0.32, 62), (14, 0.25, 66)]},
        ],
    )

    # --- COMBAT : taiko drive, tense low koto, sharp flute
    compose_track(
        "music_combat.ogg", bpm=132, bars=16, base_midi=50, scale=IN_SCALE, seed=33,
        layers=[
            {"kind": "drone", "gain": 0.14, "shift": 0},
            {"kind": "taiko", "gain": 0.42, "pan": 0.05,
             "pattern": [(0, 0.95, 55), (2, 0.45, 68), (4, 0.8, 58), (6, 0.4, 66),
                         (8, 0.9, 55), (10, 0.5, 70), (11, 0.35, 64), (12, 0.8, 58),
                         (14, 0.55, 66), (15, 0.4, 72)]},
            {"kind": "taiko", "gain": 0.2, "pan": -0.35,
             "pattern": [(3, 0.35, 84), (7, 0.35, 88), (13, 0.3, 86)]},
            {"kind": "koto", "gain": 0.26, "oct": 0, "pan": -0.2, "bright": 0.75, "prob": 0.85, "dur": 0.7,
             "pattern": [(0, 0, 0.8), (1, 1, 0.45), (2, 0, 0.6), (3, 2, 0.5), (4, 0, 0.7), (5, 1, 0.45),
                         (6, 3, 0.6), (7, 2, 0.45), (8, 0, 0.8), (9, 1, 0.45), (10, 0, 0.6), (11, 4, 0.5),
                         (12, 3, 0.65), (13, 2, 0.45), (14, 1, 0.55), (15, 0, 0.5)]},
            {"kind": "flute", "gain": 0.22, "oct": 12, "breath": 1.4, "pan": 0.3,
             "phrases": [
                 [(0, 4, 0.85, 1.4), (1.5, 3, 0.7, 0.6)],
                 [(0, 0, 0.8, 1.0), (1.0, 1, 0.7, 0.9)],
                 [(0, 3, 0.85, 1.6), (1.75, 2, 0.7, 0.7)],
                 [(0, 1, 0.8, 0.8), (0.5, 0, 0.7, 1.2)],
             ]},
        ],
    )

    # --- WORLD MAP : calm scroll reading music
    compose_track(
        "music_map.ogg", bpm=66, bars=10, base_midi=60, scale=HIRAJO, seed=44,
        layers=[
            {"kind": "drone", "gain": 0.12, "shift": -12},
            {"kind": "koto", "gain": 0.3, "oct": 12, "pan": -0.15, "bright": 0.5, "prob": 0.85, "dur": 2.6,
             "pattern": [(0, 4, 0.65), (2, 2, 0.5), (4, 3, 0.55), (6, 1, 0.5),
                         (8, 2, 0.6), (10, 0, 0.5), (12, 1, 0.55), (14, 2, 0.45)]},
            {"kind": "bell", "gain": 0.22, "every": 2, "pattern": [(2, 4, 0.45), (10, 2, 0.35)]},
            {"kind": "flute", "gain": 0.2, "oct": 12, "breath": 1.1,
             "phrases": [[(0, 3, 0.8, 2.4), (3.0, 2, 0.65, 1.2)], [(0, 4, 0.75, 3.0)]]},
        ],
    )

    # --- VICTORY : short resolving sting
    stereo = np.zeros((int(SR * 7.0), 2))
    root = 440.0 * 2 ** ((62 - 69) / 12)
    for i, deg in enumerate([0, 2, 3, 4, 5]):
        place(stereo, karplus(note_hz(root, HIRAJO[deg % 5] + 12 * (deg // 5) + 12), 3.0, 0.7) * 0.55, i * 0.16, -0.2 + 0.1 * i)
    place(stereo, taiko(1.0, 55) * 0.6, 0.0)
    place(stereo, taiko(1.0, 55) * 0.45, 0.85)
    place(stereo, bell(note_hz(root, 24), 4.0) * 0.5, 0.85, 0.2)
    place(stereo, shakuhachi(note_hz(root, 19), 3.0) * 0.35, 0.6, 0.1)
    l = reverb(stereo[:, 0], 0.3, 3.0, 1.2)
    r = reverb(stereo[:, 1], 0.3, 3.0, 1.2)
    out = normalize(np.stack([l, r], 1)[: int(SR * 6.2)], 0.9)
    write_ogg(os.path.join(MUSIC_DIR, "sting_victory.ogg"), out)

    # --- DEFEAT : low falling sting
    stereo = np.zeros((int(SR * 5.0), 2))
    place(stereo, taiko(1.4, 46) * 0.8, 0.0)
    place(stereo, shakuhachi(220.0, 3.2, breath=1.4, vibrato=0.6) * 0.45, 0.15)
    place(stereo, karplus(146.8, 3.5, 0.35) * 0.4, 0.5, -0.2)
    l = reverb(stereo[:, 0], 0.35, 3.2, 1.4)
    r = reverb(stereo[:, 1], 0.35, 3.2, 1.4)
    write_ogg(os.path.join(MUSIC_DIR, "sting_defeat.ogg"), normalize(np.stack([l, r], 1)[: int(SR * 4.6)], 0.9))


# ----------------------------------------------------------------- sfx
def mono(x, gain=1.0):
    return np.stack([x, x], 1) * gain


def build_sfx():
    print("Synthesizing sound effects...")
    sfx = {}

    # UI blip : soft wooden tick
    t = t_axis(0.11)
    x = np.sin(2 * np.pi * 1250 * t) * np.exp(-t * 46) + 0.35 * np.sin(2 * np.pi * 2480 * t) * np.exp(-t * 70)
    sfx["ui_move.ogg"] = x * 0.55

    # UI confirm : koto pluck + tiny bell
    k = karplus(note_hz(440, 12), 0.5, 0.75)
    b = bell(note_hz(440, 24), 0.7) * 0.22
    x = np.zeros(int(SR * 0.75))
    x[: len(k)] += k * 0.8
    x[: len(b)] += b
    sfx["ui_confirm.ogg"] = x * 0.9

    # UI back : lower pluck
    sfx["ui_back.ogg"] = karplus(note_hz(440, 5), 0.4, 0.5) * 0.8

    # UI page / whoosh
    t = t_axis(0.35)
    x = wind_noise(0.35, 400, 3800) * np.sin(np.pi * t / 0.35) ** 2
    sfx["ui_page.ogg"] = normalize(x, 0.5)

    # Sword slash : airy swish + metallic shimmer
    t = t_axis(0.34)
    n = rng.standard_normal(len(t))
    sweep = highpass(n, 900) * np.sin(np.pi * t / 0.34) ** 2
    ring = np.sin(2 * np.pi * (2600 + 900 * t / 0.34) * t) * np.exp(-t * 18) * 0.4
    sfx["slash.ogg"] = normalize(sweep * 0.9 + ring, 0.78)

    # Sword hit (non-graphic): taiko-like thud + wood crack
    t = t_axis(0.3)
    thud = np.sin(2 * np.pi * (120 + 90 * np.exp(-t * 40)) * t) * np.exp(-t * 16)
    crack = highpass(rng.standard_normal(len(t)), 1200) * np.exp(-t * 55) * 0.8
    sfx["hit.ogg"] = normalize(thud + crack, 0.85)

    # Player hurt : dull hit + low tone
    t = t_axis(0.38)
    thud = np.sin(2 * np.pi * (95 + 60 * np.exp(-t * 25)) * t) * np.exp(-t * 11)
    grind = lowpass(rng.standard_normal(len(t)), 900) * np.exp(-t * 20) * 0.6
    sfx["hurt.ogg"] = normalize(thud + grind, 0.8)

    # Enemy defeated : dispersing ink (filtered noise + bell fall)
    t = t_axis(0.9)
    ink = lowpass(rng.standard_normal(len(t)), 1500) * np.exp(-t * 5) * 0.8
    fall = np.sin(2 * np.pi * (520 - 300 * t / 0.9) * t) * np.exp(-t * 6) * 0.5
    sfx["enemy_down.ogg"] = normalize(ink + fall, 0.8)

    # Dodge : cloth whoosh
    t = t_axis(0.28)
    x = highpass(lowpass(rng.standard_normal(len(t)), 2400), 500) * np.sin(np.pi * t / 0.28) ** 2
    sfx["dodge.ogg"] = normalize(x, 0.6)

    # Jump / land : cloth + soft thump
    t = t_axis(0.22)
    sfx["jump.ogg"] = normalize(highpass(rng.standard_normal(len(t)), 700) * np.exp(-t * 22) * np.sin(np.pi * t / 0.22), 0.5)
    t = t_axis(0.2)
    sfx["land.ogg"] = normalize(np.sin(2 * np.pi * 85 * t) * np.exp(-t * 22) + lowpass(rng.standard_normal(len(t)), 700) * np.exp(-t * 36) * 0.5, 0.6)

    # Footsteps (grass/stone) 3 variations
    for i in range(3):
        t = t_axis(0.14)
        noise = lowpass(rng.standard_normal(len(t)), 900 + i * 220) * np.exp(-t * 60)
        noise[: int(0.006 * SR)] *= 0.3
        body = np.sin(2 * np.pi * (110 + i * 18) * t) * np.exp(-t * 55) * 0.35
        sfx[f"step_{i+1}.ogg"] = normalize(noise + body, 0.42)

    # Horse hooves (4-beat gallop loop, 1.0s)
    loop_len = int(SR * 1.0)
    x = np.zeros(loop_len)
    for off, amp, pitch in [(0.0, 0.95, 88), (0.16, 0.7, 102), (0.36, 0.9, 84), (0.52, 0.75, 98)]:
        t = t_axis(0.16)
        h = np.sin(2 * np.pi * (pitch + 50 * np.exp(-t * 48)) * t) * np.exp(-t * 34)
        h += lowpass(rng.standard_normal(len(t)), 1300) * np.exp(-t * 70) * 0.5
        i0 = int(off * SR)
        n = min(len(h), loop_len - i0)
        x[i0:i0 + n] += h[:n] * amp
    # crossfade loop seam
    f = int(0.01 * SR)
    x[:f] *= np.linspace(0, 1, f)
    x[-f:] *= np.linspace(1, 0, f)
    sfx["horse_gallop.ogg"] = normalize(x, 0.62)

    # Horse trot (2 beats loop 0.7s)
    loop_len = int(SR * 0.7)
    x = np.zeros(loop_len)
    for off, amp, pitch in [(0.0, 0.9, 92), (0.35, 0.8, 100)]:
        t = t_axis(0.15)
        h = np.sin(2 * np.pi * (pitch + 45 * np.exp(-t * 46)) * t) * np.exp(-t * 36)
        h += lowpass(rng.standard_normal(len(t)), 1100) * np.exp(-t * 70) * 0.4
        i0 = int(off * SR)
        n = min(len(h), loop_len - i0)
        x[i0:i0 + n] += h[:n] * amp
    x[-int(0.01 * SR):] *= np.linspace(1, 0, int(0.01 * SR))
    sfx["horse_trot.ogg"] = normalize(x, 0.5)

    # Horse whinny (soft)
    t = t_axis(0.75)
    freq = 760 + 360 * np.sin(np.pi * np.clip(t / 0.75, 0, 1)) ** 0.7 - 200 * t
    ph = 2 * np.pi * np.cumsum(freq) / SR
    wh = np.sin(ph) * (0.55 + 0.45 * np.sin(2 * np.pi * 13 * t)) * env_adsr(len(t), 0.05, 0.2, 0.7, 0.25)
    wh += highpass(rng.standard_normal(len(t)), 1500) * 0.1 * env_adsr(len(t), 0.05, 0.2, 0.7, 0.25)
    sfx["horse_whinny.ogg"] = normalize(wh, 0.55)

    # Interaction / shrine chime
    b1 = bell(note_hz(440, 24), 1.4)
    b2 = bell(note_hz(440, 31), 1.2) * 0.6
    x = np.zeros(int(SR * 1.5))
    x[: len(b1)] += b1
    x[int(0.09 * SR): int(0.09 * SR) + len(b2)] += b2 * 0.6
    sfx["interact.ogg"] = normalize(x, 0.7)

    # Objective / notification
    x = np.zeros(int(SR * 1.1))
    k = karplus(note_hz(440, 19), 1.0, 0.7) * 0.7
    x[: len(k)] += k
    b = bell(note_hz(440, 31), 0.9) * 0.35
    x[int(0.12 * SR): int(0.12 * SR) + len(b)] += b
    sfx["notify.ogg"] = normalize(x, 0.72)

    # Ink splash (ability burst)
    t = t_axis(0.6)
    x = lowpass(rng.standard_normal(len(t)), 1400) * np.exp(-t * 7)
    x += np.sin(2 * np.pi * 70 * t) * np.exp(-t * 9) * 0.7
    sfx["ink_burst.ogg"] = normalize(x, 0.8)

    for name, x in sfx.items():
        write_ogg(os.path.join(SFX_DIR, name), mono(np.asarray(x, dtype=np.float64)), quality="5")


if __name__ == "__main__":
    os.makedirs(MUSIC_DIR, exist_ok=True)
    os.makedirs(SFX_DIR, exist_ok=True)
    build_music()
    build_sfx()
    print("Audio generation complete.")
