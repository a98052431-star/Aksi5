#!/usr/bin/env python3
"""AKAI: original looping ambience beds (wind through bamboo, rain, water)."""
import numpy as np, sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import generate_audio as A

def loopify(x, seconds, xfade=1.4):
    n = int(A.SR * seconds); f = int(A.SR * xfade)
    out = x[:n].copy()
    out[:f] = out[:f] * np.linspace(0, 1, f) + x[n:n+f] * np.linspace(1, 0, f)
    return out

def amb_wind(seconds=24.0):
    n = int(A.SR * (seconds + 2.0))
    t = np.arange(n) / A.SR
    w = A.wind_noise(seconds + 2.0, 180, 1400, 0.07)
    # two decorrelated channels with slow gusts
    l = w * (0.55 + 0.35 * np.sin(2*np.pi*0.11*t) + 0.12 * np.sin(2*np.pi*0.27*t + 1.0))
    r = np.roll(w, 900) * (0.55 + 0.35 * np.sin(2*np.pi*0.09*t + 2.2) + 0.12 * np.sin(2*np.pi*0.31*t))
    # bamboo rustle: sparse high-frequency swishes
    for k in range(26):
        s = np.random.default_rng(k+5).uniform(0.05, 0.92) * seconds
        d = 0.7
        tt = np.arange(int(A.SR*d)) / A.SR
        sw = A.highpass(A.lowpass(np.random.default_rng(100+k).standard_normal(len(tt)), 5200), 1600) * np.sin(np.pi*tt/d)**2 * 0.10
        i = int(s * A.SR); l[i:i+len(sw)] += sw; r[i:i+len(sw)] += np.roll(sw, 140)
    # distant bird calls (soft, occasional)
    for k, freq in enumerate([2100, 2650, 1900, 2400, 2850]):
        s = 3.1 + k * 4.3
        tt = np.arange(int(A.SR*0.22)) / A.SR
        f = freq * (1 + 0.25*np.sin(2*np.pi*9*tt))
        ch = np.sin(2*np.pi*np.cumsum(f)/A.SR) * np.exp(-tt*12) * 0.055
        i = int(s * A.SR); l[i:i+len(ch)] += ch * 0.4; r[i:i+len(ch)] += ch
    stereo = np.stack([loopify(l, seconds), loopify(r, seconds)], 1)
    A.write_ogg(os.path.join(A.SFX_DIR, "amb_wind.ogg"), A.normalize(stereo, 0.55))

def amb_water(seconds=18.0):
    n = int(A.SR * (seconds + 2.0)); t = np.arange(n) / A.SR
    src = np.random.default_rng(42).standard_normal(n)
    hi = A.highpass(A.lowpass(src, 4200), 700)
    flow = hi * (0.72 + 0.18 * np.sin(2*np.pi*0.19*t) + 0.10 * np.sin(2*np.pi*0.43*t + 1.2))
    l = flow; r = np.roll(flow, 700)
    stereo = np.stack([loopify(l, seconds), loopify(r, seconds)], 1)
    A.write_ogg(os.path.join(A.SFX_DIR, "amb_water.ogg"), A.normalize(stereo, 0.45))

if __name__ == "__main__":
    amb_wind(); amb_water()
