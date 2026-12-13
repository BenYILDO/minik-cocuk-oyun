# Procedural cartoon SFX generator. Usage: py -3 -I make_sfx.py <out_dir>
import math, random, struct, sys, wave, os
R = 22050
TAU = math.pi * 2
random.seed(7)

def n(sec): return int(sec * R)
def zeros(sec): return [0.0] * n(sec)

def env_ad(i, total, a=0.005, d_pow=3.0):
    t = i / R
    at = min(1.0, t / a) if a > 0 else 1.0
    return at * (1.0 - i / total) ** d_pow

def tone(f0, sec, f1=None, wave_="sine", a=0.004, d_pow=3.0, vib=0.0, vibf=0.0):
    out = []
    ph = 0.0
    N = n(sec)
    f1 = f0 if f1 is None else f1
    for i in range(N):
        f = f0 + (f1 - f0) * (i / N)
        if vib:
            f *= 1.0 + vib * math.sin(TAU * vibf * i / R)
        ph += TAU * f / R
        if wave_ == "sine": v = math.sin(ph)
        elif wave_ == "tri": v = 2 / math.pi * math.asin(math.sin(ph))
        elif wave_ == "square": v = 1.0 if math.sin(ph) >= 0 else -1.0
        elif wave_ == "soft": v = math.sin(ph) + 0.3 * math.sin(2 * ph) + 0.1 * math.sin(3 * ph)
        elif wave_ == "saw": v = 2 * ((ph / TAU) % 1.0) - 1
        else: v = math.sin(ph)
        out.append(v * env_ad(i, N, a, d_pow))
    return out

def lowpass(x, cutoff):
    a = 1 - math.exp(-TAU * cutoff / R)
    y = 0.0; o = []
    for s in x:
        y += a * (s - y); o.append(y)
    return o

def highpass(x, cutoff):
    lp = lowpass(x, cutoff)
    return [s - l for s, l in zip(x, lp)]

def noise(sec, a=0.003, d_pow=3.0):
    N = n(sec)
    return [(random.random() * 2 - 1) * env_ad(i, N, a, d_pow) for i in range(N)]

def mix(*parts):
    L = max(len(p[1]) + p[0] for p in parts)
    out = [0.0] * L
    for off, p, g in [(p[0], p[1], p[2] if len(p) > 2 else 1.0) for p in parts]:
        for i, s in enumerate(p):
            out[off + i] += s * g
    return out

def at(t, x, g=1.0): return (n(t), x, g)

def norm(x, peak=0.7):
    m = max(abs(s) for s in x) or 1.0
    return [s / m * peak for s in x]

def fade_edges(x, ms=4):
    k = int(R * ms / 1000)
    for i in range(min(k, len(x))):
        x[i] *= i / k
        x[-1 - i] *= i / k
    return x

def save(dirp, name, x, peak=0.7):
    x = fade_edges(norm(x, peak))
    with wave.open(os.path.join(dirp, name + ".wav"), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(R)
        w.writeframes(b"".join(struct.pack("<h", int(max(-1, min(1, s)) * 32000)) for s in x))

def save_loop(dirp, name, x, peak=0.6):
    x = norm(x, peak)
    with wave.open(os.path.join(dirp, name + ".wav"), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(R)
        w.writeframes(b"".join(struct.pack("<h", int(s * 32000)) for s in x))

def note(f, sec=0.18, g=1.0, wave_="soft", d=2.5):
    return tone(f, sec, wave_=wave_, d_pow=d)

def arp(freqs, step, sec, wave_="soft", d=2.5):
    return mix(*[at(i * step, note(f, sec, wave_=wave_, d=d)) for i, f in enumerate(freqs)])

def build(out):
    os.makedirs(out, exist_ok=True)
    S = lambda name, x, p=0.7: save(out, name, x, p)

    S("ui_click", tone(900, 0.05, 650, "soft", d_pow=2.0), 0.5)
    S("ui_open", mix(at(0, tone(520, 0.07, 600, "soft")), at(0.06, tone(780, 0.1, 820, "soft"))), 0.5)
    S("ui_close", mix(at(0, tone(780, 0.07, 700, "soft")), at(0.06, tone(500, 0.1, 460, "soft"))), 0.45)
    S("coin", mix(at(0, tone(988, 0.06, wave_="tri")), at(0.06, tone(1319, 0.3, wave_="tri", d_pow=2.2)),
                  at(0.06, tone(2638, 0.2, wave_="sine", d_pow=3), 0.25)), 0.55)
    S("coin_spend", mix(at(0, tone(700, 0.05, 700, "tri")), at(0.05, tone(520, 0.12, 480, "tri"))), 0.45)
    S("buy", arp([523, 659, 784, 1047], 0.07, 0.22, "tri"), 0.6)
    S("sell", mix(at(0, arp([1047, 1319], 0.09, 0.25, "tri")), at(0.2, arp([1568, 1319, 1568], 0.06, 0.3, "tri"), 0.8)), 0.6)
    S("error", mix(at(0, tone(262, 0.12, 250, "soft", d_pow=1.5)), at(0.14, tone(196, 0.2, 185, "soft", d_pow=2))), 0.5)
    rustle = lowpass(noise(0.2, 0.01, 2.0), 1800)
    S("plant", mix(at(0, tone(190, 0.12, 90, "sine", d_pow=2.5)), at(0.02, rustle, 0.7)), 0.65)

    # water: soft watering-can pour: low-passed noise with slow randomized trickle + soft droplets
    N = n(0.95)
    wn = lowpass(lowpass([(random.random() * 2 - 1) for _ in range(N)], 2600), 2200)
    wn = highpass(wn, 250)
    # smooth random modulation (sum of incommensurate slow sines, random phases)
    mods = [(3.1 + random.random() * 2, random.random() * TAU, 0.18), (7.3 + random.random() * 3, random.random() * TAU, 0.12),
            (11.7 + random.random() * 4, random.random() * TAU, 0.08)]
    wn = [s_ * (0.7 + sum(a_ * math.sin(TAU * f_ * i / R + p_) for f_, p_, a_ in mods)) *
          min(1, i / (0.12 * R)) * min(1, (N - i) / (0.25 * R)) for i, s_ in enumerate(wn)]
    drops = []
    for k in range(4):
        t = 0.15 + random.random() * 0.65
        f = 280 + random.random() * 200
        drops.append(at(t, tone(f, 0.09, f * 1.5, "sine", a=0.01, d_pow=2.5), 0.22))
    S("water", mix(at(0, wn, 1.0), *drops), 0.45)

    S("harvest", mix(at(0, tone(380, 0.09, 900, "soft", d_pow=1.5)), at(0.09, tone(1320, 0.2, wave_="tri", d_pow=2.5), 0.7),
                      at(0.13, tone(1760, 0.18, wave_="tri", d_pow=3), 0.45)), 0.65)
    S("unlock", arp([659, 784, 988, 1319, 1568], 0.09, 0.35, "tri"), 0.65)
    S("level_up", mix(at(0, arp([523, 659, 784, 1047, 1319], 0.1, 0.4, "soft")),
                       at(0.5, arp([1047, 1319, 1568], 0.0, 0.7, "soft"), 0.6)), 0.65)
    S("quest", mix(at(0, note(659, 0.15, wave_="tri")), at(0.13, note(784, 0.15, wave_="tri")), at(0.26, note(1047, 0.45, wave_="tri", d=2)),
                    at(0.26, note(1319, 0.45, wave_="tri", d=2), 0.5)), 0.65)
    S("celebrate", mix(at(0, arp([523, 659, 784, 1047], 0.11, 0.3, "tri")), at(0.5, arp([1047, 1319, 1568, 2093], 0.08, 0.5, "tri"), 0.8),
                        at(0.55, arp([523, 659, 784], 0.0, 0.9, "soft"), 0.5),
                        at(0.9, mix(at(0, noise(0.35, 0.002, 4.0), 0.0)), 0.0)), 0.7)
    S("jump", tone(320, 0.17, 760, "soft", d_pow=1.6), 0.5)
    S("land", mix(at(0, tone(130, 0.12, 70, "sine", d_pow=2.5)), at(0, lowpass(noise(0.08, 0.001, 3), 1500), 0.5)), 0.6)
    for k in range(4):
        cut = 700 + random.random() * 500
        body = lowpass(noise(0.07, 0.002, 2.5), cut)
        thump = tone(110 + k * 12, 0.05, 80, "sine", d_pow=2)
        S("step_grass_%d" % (k + 1), mix(at(0, body, 1.0), at(0, thump, 0.5)), 0.32)
    S("door", mix(at(0, tone(160, 0.1, 100, "sine", d_pow=2.5), 0.9), at(0, lowpass(noise(0.07, 0.001, 3), 2200), 0.5),
                   at(0.12, tone(1400, 0.04, 1000, "tri", d_pow=2), 0.4)), 0.6)
    def hornnote(f, sec):
        N = n(sec); out = []; ph = 0.0
        for i in range(N):
            ph += TAU * f / R
            v = math.sin(ph) + 0.18 * math.sin(2 * ph) + 0.06 * math.sin(3 * ph)
            e = min(1.0, i / 300) * min(1.0, (N - i) / 500)
            out.append(v * e)
        return out
    horn = lowpass(mix(at(0, hornnote(494, 0.26)), at(0.32, hornnote(622, 0.28))), 1500)
    S("horn", horn, 0.5)
    S("car_land", mix(at(0, tone(100, 0.28, 45, "sine", d_pow=2.2), 1.0), at(0, lowpass(noise(0.15, 0.001, 3), 1200), 0.6),
                       at(0.05, tone(220, 0.2, 140, "tri", d_pow=3), 0.25)), 0.75)

    def bandpass(x, lo, hi): return highpass(lowpass(x, hi), lo)
    def yap(f0, f1, sec, breath):
        N = n(sec); out = []; ph = 0.0
        for i in range(N):
            t = i / N
            f = (f0 + (f1 - f0) * min(1.0, t * 2.0)) * (1 + 0.015 * math.sin(TAU * 35 * i / R))
            ph += TAU * f / R
            # warm, band-limited source: a few harmonics only
            v = math.sin(ph) + 0.6 * math.sin(2 * ph) + 0.35 * math.sin(3 * ph) + 0.2 * math.sin(4 * ph)
            out.append(v)
        nz = lowpass([random.random() * 2 - 1 for _ in range(N)], 3000)
        low = bandpass(out, 300, 900); hi_ = bandpass(out, 1500, 2500)
        nb = bandpass(nz, 500, 2500)
        y = []
        for i in range(N):
            t = i / N
            e = min(1.0, i / 260) * (1 - t) ** 1.2
            y.append((1.0 * low[i] + 0.25 * hi_[i] + breath * nb[i] + 0.25 * out[i]) * e)
        return lowpass(y, 3200)
    bark_specs = [((520, 310, 0.14, 0.12), (540, 320, 0.15, 0.14), 0.22),
                  ((480, 300, 0.15, 0.10), (510, 310, 0.13, 0.12), 0.23),
                  ((550, 330, 0.12, 0.14), (500, 300, 0.14, 0.10), 0.20)]
    for k, (a1, a2, gap) in enumerate(bark_specs):
        S("bark_%d" % (k + 1), mix(at(0, yap(*a1)), at(gap, yap(*a2), 0.9)), 0.6)
    S("whistle", tone(1500, 0.55, 2300, "sine", a=0.03, d_pow=0.8, vib=0.03, vibf=26), 0.4)
    S("pop", tone(500, 0.06, 900, "soft", d_pow=2), 0.5)
    S("thud", mix(at(0, tone(120, 0.1, 70, "sine", d_pow=2.5)), at(0, lowpass(noise(0.06, 0.001, 3), 900), 0.4)), 0.55)
    N = n(0.45)
    sp = lowpass([(random.random() * 2 - 1) * math.sin(math.pi * i / N) ** 1.5 for i in range(N)], 2800)
    S("splash", mix(at(0, sp, 0.9), at(0.1, tone(600, 0.08, 1000, "sine"), 0.3), at(0.2, tone(700, 0.07, 1100, "sine"), 0.25)), 0.55)

    # ---- loops
    # engine: exactly periodic over 2 s (all component freqs are multiples of 0.5 Hz), sines start at
    # zero phase => starts/ends at a zero crossing, no DC. Soft-clipped, band-limited, gentle 7 Hz putt.
    N = 2 * R
    comps = [(50.0, 1.0), (100.5, 0.6), (149.5, 0.35), (201.0, 0.25), (75.0, 0.4), (250.5, 0.1)]
    eng = []
    for i in range(N):
        t = i / R
        v = sum(a * math.sin(TAU * f * t) for f, a in comps)
        v *= 1.0 + 0.22 * math.sin(TAU * 7 * t)
        eng.append(math.tanh(v * 0.9))
    mean = sum(eng) / N
    eng = [e - mean for e in eng]
    save_loop(out, "engine_loop", eng, 0.5)

    # wind/leaf bed: very soft filtered noise, crossfaded into a seamless 6 s loop
    L = n(6.0); X = n(0.5)
    raw = lowpass(highpass([random.random() * 2 - 1 for _ in range(L + X)], 200), 900)
    bed = raw[:L]
    for i in range(X):
        w = i / X
        bed[i] = bed[i] * w + raw[L + i] * (1 - w)
    bed = [b * (0.7 + 0.3 * math.sin(TAU * i / L * 2)) for i, b in enumerate(bed)]
    save_loop(out, "wind_loop", bed, 0.35)

    # one-shot bird calls, deliberately different contours
    def syl(f0, f1, sec, vib=0.0, vf=30.0): return tone(f0, sec, f1, "sine", a=0.012, d_pow=1.0, vib=vib, vibf=vf)
    def seq(items):
        t = 0.0; parts = []
        for f0, f1, sec, gap, g in items:
            parts.append(at(t, syl(f0, f1, sec), g)); t += sec + gap
        return mix(*parts)
    S("bird_1", seq([(3200, 4200, 0.07, 0.05, 1.0), (3600, 4600, 0.07, 0.05, 0.9), (3300, 4300, 0.08, 0, 0.8)]), 0.5)
    S("bird_2", seq([(4800, 2800, 0.16, 0.08, 1.0), (4200, 2500, 0.2, 0, 0.8)]), 0.5)
    S("bird_3", mix(at(0, tone(2400, 0.45, 3400, "sine", a=0.02, d_pow=1.0, vib=0.05, vibf=28)),
                    at(0.5, tone(3000, 0.12, 2400, "sine", a=0.01, d_pow=1.5), 0.7)), 0.5)
    S("bird_4", seq([(2600, 2600, 0.05, 0.04, 1.0)] * 5), 0.45)
    S("bird_5", seq([(3800, 3000, 0.1, 0.06, 1.0), (2800, 3900, 0.12, 0.06, 0.9), (4500, 3500, 0.07, 0.1, 0.7), (3200, 2600, 0.15, 0, 0.8)]), 0.5)
    S("bird_6", mix(at(0, tone(3500, 0.3, 3500, "sine", a=0.02, d_pow=0.8, vib=0.12, vibf=45)), at(0.4, syl(4400, 3000, 0.14), 0.8)), 0.45)

if __name__ == "__main__":
    build(sys.argv[1])
