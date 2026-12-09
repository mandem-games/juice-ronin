"""Juice Ronin 8-bit audio, all synthesized here (own sounds, no samples).
  python tools/sfx.py  -> tools/out/audio/sfx_sheet.ogg (all effects in one file, played by PlaybackRegion),
                          theme.ogg, hunt.ogg, boss.ogg (seamless loops) and src/.../SfxMap.luau (name -> start, length).
Voices: square (duty 12.5/25/50%), triangle, LFSR noise; envelopes and pitch sweeps; light 6-bit crush for the NES-ish grit."""
import os, subprocess, numpy as np

SR = 44100
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "tools", "out", "audio")
os.makedirs(OUT, exist_ok=True)

# ------------------------------------------------------------------ voices
def phase(freq, n):
    f = np.broadcast_to(np.asarray(freq, dtype=np.float64), (n,))
    return np.cumsum(f / SR)

def square(freq, n, duty=0.5):
    p = phase(freq, n) % 1.0
    return np.where(p < duty, 1.0, -1.0)

def tri(freq, n):
    p = phase(freq, n) % 1.0
    t = 4 * np.abs(p - 0.5) - 1
    return np.round(t * 7) / 7  # 4-bit stepped triangle like the NES

_lfsr_cache = {}
def noise(n, rate=SR, short=False):
    """LFSR noise resampled to `rate` steps per second (lower = darker)."""
    key = short
    if key not in _lfsr_cache:
        reg, out = 1, np.empty(32767 * 2, dtype=np.float64)
        tap = 6 if short else 1
        for i in range(out.size):
            bit = (reg ^ (reg >> tap)) & 1
            reg = (reg >> 1) | (bit << 14)
            out[i] = 1.0 if reg & 1 else -1.0
        _lfsr_cache[key] = out
    src = _lfsr_cache[key]
    rate = np.broadcast_to(np.asarray(rate, dtype=np.float64), (n,))
    idx = (np.cumsum(rate / SR)).astype(np.int64) % src.size
    return src[idx]

def env(n, a=0.002, d=0.0, s=1.0, r=0.05, total=None):
    t = np.arange(n) / SR
    total = total or n / SR
    e = np.ones(n)
    if a > 0: e = np.minimum(e, t / a)
    if d > 0: e = np.where(t > a, np.maximum(s, 1 - (1 - s) * (t - a) / d), e)
    rel = np.clip((total - t) / max(r, 1e-4), 0, 1)
    return e * rel

def sweep(f0, f1, n, curve=1.0):
    k = np.linspace(0, 1, n) ** curve
    return f0 * (f1 / f0) ** k

def secs(x): return int(SR * x)

def crush(x, bits=6):
    q = 2 ** (bits - 1)
    return np.round(x * q) / q

def mix(*parts):
    n = max(p.size for p in parts)
    out = np.zeros(n)
    for p in parts: out[:p.size] += p
    return out

def seq(*parts, gap=0.0):
    out = []
    for p in parts:
        out.append(p)
        if gap: out.append(np.zeros(secs(gap)))
    return np.concatenate(out)

def note_hz(name):
    names = {"C": -9, "C#": -8, "D": -7, "D#": -6, "E": -5, "F": -4, "F#": -3, "G": -2, "G#": -1, "A": 0, "A#": 1, "B": 2}
    pitch, octave = name[:-1], int(name[-1])
    return 440.0 * 2 ** ((names[pitch] + (octave - 4) * 12) / 12)

def blip(f, dur, duty=0.5, vol=0.5, a=0.002, r=None, slide=None, vib=0):
    n = secs(dur)
    fr = sweep(f, slide, n) if slide else np.full(n, float(f))
    if vib: fr = fr * (1 + vib * np.sin(2 * np.pi * 7 * np.arange(n) / SR))
    return square(fr, n, duty) * env(n, a=a, r=r if r is not None else dur * 0.7) * vol

def arp(notes, step, duty=0.25, vol=0.4, last=None):
    parts = [blip(note_hz(x), step, duty, vol, r=step * 0.8) for x in notes]
    if last: parts.append(blip(note_hz(last[0]), last[1], duty, vol, r=last[1] * 0.9))
    return np.concatenate(parts)

def nz(dur, rate0, rate1=None, vol=0.5, short=False, r=None, a=0.001):
    n = secs(dur)
    rate = sweep(rate0, rate1, n) if rate1 else rate0
    return noise(n, rate, short) * env(n, a=a, r=r if r is not None else dur) * vol

# ------------------------------------------------------------------ effects
FX = {}
def fx(name):
    def deco(fn):
        FX[name] = fn
        return fn
    return deco

# UI
@fx("click")
def _(): return blip(1400, 0.035, 0.25, 0.35, r=0.03)
@fx("open")
def _(): return seq(blip(700, 0.04, 0.25, 0.3), blip(1050, 0.06, 0.25, 0.3))
@fx("close")
def _(): return seq(blip(1050, 0.04, 0.25, 0.28), blip(700, 0.06, 0.25, 0.28))
@fx("tab")
def _(): return blip(900, 0.03, 0.125, 0.3, slide=1300)
@fx("deny")
def _(): return seq(blip(220, 0.07, 0.5, 0.35), blip(165, 0.12, 0.5, 0.35))
@fx("buy")
def _(): return seq(blip(note_hz("E6"), 0.045, 0.25, 0.35), blip(note_hz("B6"), 0.09, 0.25, 0.35))
@fx("upgrade")  # tree node bought
def _(): return arp(["C6", "E6", "G6"], 0.045, 0.25, 0.33, last=("C7", 0.14))
@fx("claim")  # quest / daily reward
def _(): return mix(arp(["G5", "C6", "E6", "G6"], 0.06, 0.5, 0.3, last=("C7", 0.3)), nz(0.5, 9000, 4000, 0.06, short=True))
@fx("coin")
def _(): return seq(blip(note_hz("B6"), 0.035, 0.5, 0.28), blip(note_hz("E7"), 0.12, 0.5, 0.28, r=0.11))
@fx("coins")  # many coins at once (results, big payout)
def _(): return seq(*[blip(note_hz(x), 0.04, 0.5, 0.25) for x in ["B6", "E7", "B6", "E7", "G#7"]])
# hunt
@fx("swing")
def _(): return nz(0.09, 26000, 6000, 0.32, a=0.004)
@fx("hit")
def _(): return mix(nz(0.05, 12000, 3000, 0.35), blip(300, 0.05, 0.5, 0.25, slide=140))
@fx("slice")  # fruit cut through
def _(): return mix(nz(0.12, 18000, 2500, 0.3), blip(900, 0.1, 0.125, 0.25, slide=250))
@fx("splat")  # juicy kill
def _(): return mix(nz(0.16, 5000, 900, 0.35, r=0.14), blip(500, 0.12, 0.5, 0.2, slide=120))
@fx("crit")
def _(): return mix(nz(0.08, 30000, 8000, 0.3), blip(1600, 0.14, 0.125, 0.3, slide=2400), blip(800, 0.14, 0.5, 0.2, slide=1200))
@fx("double")
def _(): return seq(nz(0.05, 24000, 9000, 0.3), nz(0.07, 24000, 7000, 0.3), gap=0.025)
@fx("giant")
def _(): return mix(blip(110, 0.35, 0.5, 0.4, slide=55), nz(0.3, 3000, 400, 0.3))
@fx("star")  # power star appears
def _(): return arp(["E6", "G#6", "B6", "E7"], 0.04, 0.125, 0.3, last=("G#7", 0.2))
@fx("card")  # draft opens
def _(): return mix(arp(["A5", "C#6", "E6", "A6"], 0.05, 0.25, 0.3), nz(0.4, 10000, 3000, 0.05, short=True))
@fx("pick")  # card picked
def _(): return seq(blip(note_hz("A6"), 0.05, 0.25, 0.32), blip(note_hz("E7"), 0.16, 0.25, 0.32, vib=0.01))
@fx("item")  # tool item picked up
def _(): return blip(600, 0.12, 0.25, 0.3, slide=1800)
@fx("shuriken")
def _(): return mix(nz(0.18, 14000, 22000, 0.15, short=True), blip(1800, 0.18, 0.125, 0.15, slide=2600, vib=0.05))
@fx("boom")  # wind bomb
def _(): return mix(nz(0.45, 6000, 200, 0.55, r=0.4), blip(90, 0.3, 0.5, 0.35, slide=40))
@fx("magnet")
def _(): return mix(blip(200, 0.4, 0.5, 0.18, slide=400, vib=0.08), blip(203, 0.4, 0.25, 0.15, slide=405, vib=0.08))
@fx("dragon")
def _(): return mix(nz(0.7, 2000, 9000, 0.3, r=0.3), blip(120, 0.7, 0.5, 0.3, slide=60, vib=0.04), blip(240, 0.5, 0.25, 0.15, slide=480))
@fx("zap")  # lightning
def _(): return mix(nz(0.25, 30000, 4000, 0.4, short=True), blip(2400, 0.1, 0.125, 0.2, slide=300))
@fx("frost")
def _(): return mix(*[blip(note_hz(x), 0.3 - i * 0.05, 0.125, 0.12, a=0.001) for i, x in enumerate(["E7", "B7", "G#7", "E8"])], nz(0.3, 20000, 12000, 0.08, short=True))
@fx("seed")  # golden seed
def _(): return arp(["C7", "G7", "C8"], 0.035, 0.5, 0.25, last=("E8", 0.18))
@fx("low")  # stamina low warning
def _(): return seq(blip(880, 0.06, 0.5, 0.22), blip(880, 0.06, 0.5, 0.22), gap=0.06)
@fx("over")  # run ends
def _(): return arp(["E5", "D5", "C5"], 0.12, 0.5, 0.32, last=("A4", 0.5))
@fx("warn")  # boss incoming
def _(): return seq(*[mix(blip(note_hz("A4"), 0.14, 0.5, 0.3), blip(note_hz("A#4"), 0.14, 0.5, 0.2)) for _ in range(3)], gap=0.07)
@fx("bossin")  # big fruit lands
def _(): return mix(blip(80, 0.6, 0.5, 0.45, slide=40), nz(0.55, 2500, 150, 0.45))
@fx("bosshit")
def _(): return mix(nz(0.08, 8000, 1500, 0.4), blip(150, 0.08, 0.5, 0.35, slide=70))
@fx("bosskill")
def _(): return seq(mix(nz(0.5, 9000, 300, 0.5), blip(200, 0.5, 0.5, 0.35, slide=50)), arp(["C6", "E6", "G6", "C7", "E7", "G7"], 0.06, 0.25, 0.3, last=("C8", 0.5)))
@fx("unlock")  # new map
def _(): return mix(arp(["G5", "B5", "D6", "G6", "B6", "D7"], 0.07, 0.5, 0.28, last=("G7", 0.6)), nz(0.8, 12000, 6000, 0.04, short=True))
@fx("blade")  # new / equipped blade
def _(): return mix(nz(0.25, 4000, 22000, 0.3, a=0.03), blip(2000, 0.5, 0.125, 0.18, slide=1950, vib=0.004, a=0.05))
@fx("unsheath")
def _(): return nz(0.22, 3000, 20000, 0.32, a=0.05, r=0.08)
# shop
@fx("peg")
def _(): return blip(2200, 0.025, 0.25, 0.22, r=0.02)
@fx("bin")  # bottle lands in a bin
def _(): return blip(700, 0.06, 0.5, 0.25, slide=500)
@fx("splash")  # juicer squeezing
def _(): return nz(0.2, 3000, 800, 0.3, r=0.18)
@fx("bottle")  # bottle pops out
def _(): return blip(400, 0.07, 0.25, 0.25, slide=900)
@fx("snap")  # vending / peg special
def _(): return mix(nz(0.04, 9000, 3000, 0.35), blip(1200, 0.05, 0.125, 0.2))
@fx("rebirth")
def _():
    rise = mix(blip(110, 1.2, 0.5, 0.25, slide=880, a=0.2, r=0.1), nz(1.2, 1000, 20000, 0.15, a=0.4, r=0.1))
    return seq(rise, mix(arp(["C6", "G6", "C7", "E7", "G7"], 0.07, 0.25, 0.3, last=("C8", 0.9)), nz(1.0, 10000, 3000, 0.08, short=True)))

# ------------------------------------------------------------------ music (tracker style)
# Each track: tempo, steps per beat 4; patterns of 16th-note steps. Notes "A4", "-" = hold, "." = rest.
def render_track(bpm, bars, lead, lead2, bass, drums, duty_lead=0.25, duty2=0.125, vol=(0.16, 0.08, 0.22, 0.14)):
    step = 60 / bpm / 4
    total = bars * 16
    n_step = step * SR
    n = int(round(total * n_step))
    out = np.zeros(n)
    def voice(pattern, kind, v, duty=0.5):
        pat = pattern * (total // len(pattern) + 1)
        pat = pat[:total]
        i = 0
        while i < total:
            sym = pat[i]
            if sym in (".", "-"):
                i += 1
                continue
            j = i + 1
            while j < total and pat[j] == "-": j += 1
            a, b = int(round(i * n_step)), int(round(j * n_step))
            ln = b - a
            f = note_hz(sym)
            if kind == "tri":
                w = tri(f, ln) * env(ln, a=0.003, r=0.02)
            else:
                w = square(f * (1 + 0.004 * np.sin(2 * np.pi * 5.5 * np.arange(ln) / SR)), ln, duty)
                w *= env(ln, a=0.004, d=0.12, s=0.6, r=min(0.06, ln / SR * 0.5))
            out[a:b] += w * v
            i = j
    voice(lead, "sq", vol[0], duty_lead)
    voice(lead2, "sq", vol[1], duty2)
    voice(bass, "tri", vol[2])
    # drums: k = kick, s = snare, h = hat, o = open hat
    pat = (drums * (total // len(drums) + 1))[:total]
    for i, d in enumerate(pat):
        a = int(round(i * n_step))
        if d == "k":
            ln = secs(0.12); w = tri(sweep(160, 45, ln), ln) * env(ln, r=0.1) * 0.9
        elif d == "s":
            ln = secs(0.12); w = noise(ln, 9000) * env(ln, r=0.11) * 0.8
        elif d == "h":
            ln = secs(0.03); w = noise(ln, 30000, True) * env(ln, r=0.03) * 0.45
        elif d == "o":
            ln = secs(0.1); w = noise(ln, 26000, True) * env(ln, r=0.09) * 0.4
        else:
            continue
        b = min(n, a + ln)
        out[a:b] += w[:b - a] * vol[3]
    return out

def P(s):  # "A4 - - . C5 - ..." -> list
    return s.split()

# Theme (menu + shop): calm in-scale (A C D E G, Japanese yo flavor), 104 bpm, 16 bars
THEME_LEAD = P("""
A4 - C5 - D5 - E5 - G5 - - - E5 - - -   D5 - E5 - D5 - C5 - A4 - - - . . . .
C5 - D5 - E5 - G5 - A5 - - - G5 - E5 -  D5 - - - C5 - D5 - E5 - - - . . . .
A5 - G5 - E5 - G5 - A5 - C6 - A5 - - -  G5 - E5 - D5 - E5 - G5 - - - . . . .
E5 - D5 - C5 - D5 - E5 - G5 - E5 - D5 - C5 - A4 - C5 - D5 - A4 - - - - - - -
""")
THEME_LEAD2 = P("""
. . . . A5 . E5 . . . . . A5 . E5 .  . . . . G5 . D5 . . . . . G5 . D5 .
. . . . C6 . G5 . . . . . C6 . G5 .  . . . . A5 . E5 . . . . . A5 . E5 .
""")
THEME_BASS = P("""
A2 - - - E3 - - - A2 - - - E3 - - -  F2 - - - C3 - - - F2 - - - C3 - - -
C3 - - - G3 - - - C3 - - - G3 - - -  G2 - - - D3 - - - G2 - - - E3 - - -
""")
THEME_DRUMS = P("k . h . s . h . k . k . s . h h")

# Hunt: driving 140 bpm, 16 bars
HUNT_LEAD = P("""
E5 - E5 . G5 - A5 - . . G5 - E5 - D5 -  E5 - - - . . D5 - C5 - D5 - E5 - - -
E5 - E5 . G5 - A5 - . . C6 - A5 - G5 -  A5 - - - . . G5 - E5 - G5 - A5 - - -
C6 - A5 - G5 - A5 - C6 - D6 - C6 - A5 - G5 - - - E5 - G5 - A5 - - - . . . .
D6 - C6 - A5 - G5 - E5 - G5 - A5 - C6 - A5 - G5 - E5 - D5 - E5 - - - - - . .
""")
HUNT_LEAD2 = P("A4 . E5 . A5 . E5 . A4 . E5 . A5 . E5 .  G4 . D5 . G5 . D5 . G4 . D5 . G5 . D5 .  F4 . C5 . F5 . C5 . F4 . C5 . F5 . C5 .  E4 . B4 . E5 . B4 . E4 . B4 . E5 . G#5 .")
HUNT_BASS = P("A2 . A2 . A3 . A2 . A2 . A2 . A3 . G2 .  G2 . G2 . G3 . G2 . G2 . G2 . G3 . F2 .  F2 . F2 . F3 . F2 . F2 . F2 . F3 . E2 .  E2 . E2 . E3 . E2 . E2 . G#2 . B2 . E3 .")
HUNT_DRUMS = P("k . h k s . h . k . h k s . h o")

# Boss: tense 160 bpm, 8 bars, half-step tension (A minor / Bb)
BOSS_LEAD = P("""
A5 - - - A5 . A#5 - A5 - G5 - E5 - - -  A5 - - - A5 . C6 - A#5 - A5 - G5 - - -
E6 - D6 - C6 - A#5 - A5 - G5 - A5 - A#5 - A5 - - - - - . . E5 - G5 - A5 - - -
""")
BOSS_LEAD2 = P("A4 A4 . A4 A#4 . A4 . A4 A4 . A4 C5 . A#4 .")
BOSS_BASS = P("A1 . A2 A1 . A2 A1 . A#1 . A#2 A#1 . A#2 A#1 .  A1 . A2 A1 . A2 A1 . G1 . G2 G1 . E2 F2 G#2")
BOSS_DRUMS = P("k h s h k k s h k h s h k k s s")

def write(path, x, norm=0.9):
    x = crush(x / max(1e-9, np.max(np.abs(x))) * norm, 7)
    pcm = (np.clip(x, -1, 1) * 32767).astype("<i2")
    wav = path[:-4] + ".wav"
    import wave
    with wave.open(wav, "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes(pcm.tobytes())
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", wav, "-c:a", "libvorbis", "-q:a", "5", path], check=True)
    os.remove(wav)

def main():
    # effects sheet: each effect then 0.25 s silence (keeps regions clean even with PlaybackSpeed changes)
    parts, regions, t = [], [], 0.0
    pad = np.zeros(secs(0.25))
    for name, fn in FX.items():
        x = fn()
        peak = max(1e-9, np.max(np.abs(x)))
        x = x / peak * 0.85 * (0.75 if name in ("peg", "click", "coin", "hit", "swing") else 1.0)
        regions.append((name, t, x.size / SR))
        parts += [x, pad]
        t += (x.size + pad.size) / SR
    sheet = np.concatenate([np.zeros(secs(0.1))] + parts)
    regions = [(n, s + 0.1, l) for n, s, l in regions]
    write(os.path.join(OUT, "sfx_sheet.ogg"), sheet, norm=1.0)
    theme = render_track(104, 16, THEME_LEAD, THEME_LEAD2, THEME_BASS, THEME_DRUMS, 0.25, 0.125, (0.15, 0.06, 0.22, 0.10))
    hunt = render_track(140, 16, HUNT_LEAD, HUNT_LEAD2, HUNT_BASS, HUNT_DRUMS, 0.5, 0.125, (0.13, 0.06, 0.22, 0.14))
    boss = render_track(160, 8, BOSS_LEAD, BOSS_LEAD2, BOSS_BASS, BOSS_DRUMS, 0.25, 0.5, (0.14, 0.07, 0.24, 0.16))
    for nm, x in (("theme", theme), ("hunt", hunt), ("boss", boss)):
        write(os.path.join(OUT, nm + ".ogg"), x, 0.8)
    lua = ["-- GENERATED by tools/sfx.py: effect name -> { start, length } in seconds inside the sfx sheet audio.",
           "return {"] + ['\t%s = { %.4f, %.4f },' % (n, s, l) for n, s, l in regions] + ["}", ""]
    open(os.path.join(ROOT, "src", "ReplicatedStorage", "JuiceRonin", "SfxMap.luau"), "w", newline="\n").write("\n".join(lua))
    print("effects:", len(regions), "sheet %.1f s" % (sheet.size / SR), "| theme %.1f s, hunt %.1f s, boss %.1f s" % (theme.size / SR, hunt.size / SR, boss.size / SR))

if __name__ == "__main__":
    main()
