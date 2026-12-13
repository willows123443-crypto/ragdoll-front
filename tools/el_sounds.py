"""Recorded-sounding effects made with ElevenLabs (Sound Effects v3), dropped in over the synthesized ones.

make_sounds.py builds every sound first, then calls apply(OUT): each file in sounds/el/<name>.mp3 replaces
OUT[name]. The generated files are a few seconds long and loose (a second step, a run-up of static, a long
tail), so each one is cut to the part the game wants by SPEC below, faded, and brought to the same
loudness as the synthesized sound it replaces, so the mix the game was balanced with stays as it was.

sounds/el holds the untouched downloads; Godot ignores the folder (.gdignore), only the pack is shipped.

SPEC: name -> dict of
  start   seconds into the file to begin ("auto": just before it first gets within auto_db of its loudest)
  len     seconds to keep from there
  fin     fade in (s), fout fade out (s)
  swell   (a, b): gain ramps from a to b across the clip (a shell coming closer)
  loop    True: kept whole, its end crossfaded into its start so it repeats without a seam
  rate    stored at this sample rate instead (long loops with nothing much up top: smaller)
  min_cut (a, b): start at the quietest point between a and b (to cut off a first round of a burst)
"""
import os, subprocess
import numpy as np
import scipy.signal as sg

SR = 32000

SPEC = {
    # guns: one round each, the game plays one per shot
    "gun_rifle": dict(start=0, len=1.6, fout=1.0),
    "gun_shot": dict(start=0, len=1.5, fout=0.9),
    "gun_carbine": dict(start="auto", auto_db=10, len=1.3, fout=0.8),
    "gun_smg": dict(start=0, len=0.8, fout=0.5),
    "gun_lmg": dict(start=0, len=1.0, fout=0.7),
    "gun_hmg": dict(min_cut=(0.09, 0.15), len=1.2, fout=0.7),
    "gun_bar": dict(start=0, len=1.0, fout=0.7),
    "gun_pistol": dict(start="auto", auto_db=10, len=0.8, fout=0.5),
    "gun_shotgun": dict(start="auto", len=1.5, fout=0.9),
    "gun_sniper": dict(start=0, len=2.4, fout=1.4),
    "gun_dmr": dict(start=0, len=1.8, fout=1.0),
    "gun_atrifle": dict(start=0, len=2.6, fout=1.4),
    "gun_silenced": dict(start="auto", auto_db=10, len=0.5, fout=0.3),
    "gun_distant": dict(start=0, len=2.6, fout=1.2),
    # blasts and the sky
    "boom": dict(start="auto", len=4.0, fout=2.5),
    "far_boom": dict(start="auto", len=4.5, fout=2.5),
    "rocket": dict(start="auto", len=2.0, fout=1.0),
    "whistle": dict(start=0.85, len=1.2, fin=0.15, fout=0.05, swell=(0.2, 1.0)),
    "thunder_near": dict(start="auto", len=4.8, fout=2.0),
    "thunder_far": dict(start="auto", len=8.0, fout=3.0),
    # rounds going by and landing
    "crack": dict(start="auto", auto_db=10, len=0.3, fout=0.2),
    "whizz": dict(start=0.18, len=0.44, fin=0.05, fout=0.12),
    "rico": dict(start="auto", len=0.9, fout=0.5),
    "splash": dict(start="auto", len=0.8, fout=0.4),
    "glass": dict(start="auto", len=1.0, fout=0.4),
    # small things
    "tear": dict(start=0.2, len=0.6, fin=0.02, fout=0.25),
    "kick": dict(start="auto", len=1.2, fout=0.6),
    "door": dict(start=0.7, len=1.5, fout=0.3),
    "slam": dict(start="auto", len=1.4, fout=0.7),
    "hammer": dict(start="auto", len=0.3, fout=0.15),
    "pin": dict(start="auto", len=0.6, fout=0.3),
    "reload": dict(start=0.75, len=2.2, fout=0.1),
    "radio": dict(start=1.66, len=0.32, fin=0.02, fout=0.04),
    # a helmet knocked off landing: a clank, a bounce, a rattle (a new sound: brought to the ricochet's
    # loudness, 4 dB under it)
    "clank": dict(start="auto", auto_db=15, len=1.3, fout=0.6, like="rico", like_db=-4.0),
    "achieve": dict(start=0, len=2.4, fout=0.6),
    # men cheering when an enemy tank goes up, a whole side cheering when it wins, and a breaking squad
    # shouting to run (new sounds: as loud as a scream, a little under)
    # engines, made as seamless loops: a tank (diesel and track clatter), a truck, a jeep, a motorbike, a
    # helicopter's rotor, a propeller plane; played under each vehicle near you, pitched with its speed
    "eng_tank": dict(loop=True, rate=16000, like="wind", like_db=8.0),
    "eng_truck": dict(loop=True, rate=16000, like="wind", like_db=6.0),
    "eng_jeep": dict(loop=True, rate=16000, like="wind", like_db=5.0),
    "eng_bike": dict(loop=True, rate=16000, like="wind", like_db=5.0),
    "eng_heli": dict(loop=True, rate=16000, like="wind", like_db=9.0),
    "eng_plane": dict(loop=True, rate=16000, like="wind", like_db=9.0),
    # the weather and the night: rain, crickets, wind in the trees (loops), a far-off dog; and fire
    "amb_rain": dict(loop=True, rate=16000, like="wind", like_db=2.0),
    "amb_night": dict(loop=True, rate=16000, like="wind", like_db=-2.0),
    "amb_forest": dict(loop=True, rate=16000, like="wind", like_db=0.0),
    "amb_dog": dict(start="auto", len=4.0, fout=0.5, like="scream0", like_db=-12.0),
    "fire": dict(loop=True, rate=16000, like="wind", like_db=3.0),
    "cheer0": dict(start="auto", len=1.9, fout=0.5, like="scream0", like_db=-3.0),
    "cheer1": dict(start="auto", len=1.9, fout=0.5, like="scream0", like_db=-3.0),
    "cheer2": dict(start="auto", len=1.9, fout=0.5, like="scream0", like_db=-3.0),
    "cheer3": dict(start="auto", len=1.9, fout=0.5, like="scream0", like_db=-3.0),
    "victory0": dict(start="auto", len=6.5, fout=2.5, like="scream0", like_db=-2.0),
    "victory1": dict(start="auto", len=6.5, fout=2.5, like="scream0", like_db=-2.0),
    "victory2": dict(start="auto", len=5.5, fout=2.5, like="scream0", like_db=-2.0),
    "rout0": dict(start="auto", len=2.2, fout=0.7, like="scream0", like_db=-3.0),
    "rout1": dict(start="auto", len=2.2, fout=0.7, like="scream0", like_db=-3.0),
    "rout2": dict(start="auto", len=2.2, fout=0.7, like="scream0", like_db=-3.0),
    # feet
    "step": dict(start="auto", auto_db=12, len=0.32, fout=0.15),
    "step_floor": dict(start="auto", len=0.4, fout=0.15),
    "step_mud": dict(start="auto", auto_db=12, len=0.55, fout=0.25),
    "step_road": dict(start=0.9, len=0.45, fout=0.2),
    "step_snow": dict(start=1.05, len=0.4, fout=0.12),
    # men
    "grunt0": dict(start=0.76, len=0.45, fout=0.15),
    "grunt1": dict(start="auto", len=0.9, fout=0.35),
    "grunt2": dict(start="auto", len=0.4, fout=0.1),
    "pain0": dict(start="auto", len=0.85, fout=0.2),
    "pain1": dict(start=0.55, len=0.5, fout=0.15),
    "pain2": dict(start=0.32, len=0.45, fout=0.12),
    "scream0": dict(start=0, len=2.4, fout=0.8),
    "scream1": dict(start=0.62, len=2.1, fout=0.5),
    "scream2": dict(start="auto", len=2.0, fout=0.5),
    # the dead
    "groan0": dict(start="auto", len=3.5, fout=1.2),
    "groan1": dict(start=0, len=3.5, fout=1.0),
    "groan2": dict(start=0, len=3.5, fout=1.2),
    "snarl": dict(start="auto", len=2.5, fout=0.8),
    "screech": dict(start=0, len=2.5, fout=0.7),
    # long ones
    "wind": dict(loop=True),
    "horde": dict(loop=True),
    "win": dict(start=0, len=4.5, fout=1.5),
    "lose": dict(start=0, len=3.8, fout=1.0),
}


# The music, made with ElevenLabs Music: the title tune, and the battle music at three heats (calm,
# tense, hot), which replace the synthesized ones. Each battle piece is a minute long with a start and an
# ending, so a stretch from its middle is made to go round, between the two places that are most alike
# (the same point in the bar, the same instruments playing, found by comparing their spectra a few seconds
# at a time): the music after the end runs on for a second over the return to the start, so the turn
# can't be heard. The title tune is played through to the end of its fade and then from the top again,
# but from 14 s in: the first 20 s are so quiet (18 dB under the rest) that under the battle behind the
# title screen there seemed to be no music at all.
# name in the pack: (file, loop from (s), loop to (s), loudness (dB RMS)); to None: on to the end
MUSIC = {
    "menu": ("music_menu.mp3", 14.0, None, -16.5),
    "music_mix0": ("music_calm.mp3", 5.921, 53.034, -28.0),
    "music_mix1": ("music_tense.mp3", 5.747, 49.389, -24.0),
    "music_mix2": ("music_hot.mp3", 4.795, 50.515, -20.0),
}
MUSIC_SR = 32000


def decode2(path, rate=MUSIC_SR):
    """stereo, as (samples, 2)"""
    r = subprocess.run(["ffmpeg", "-loglevel", "error", "-i", path, "-ac", "2", "-ar", str(rate), "-f", "f32le", "-"],
                       capture_output=True, check=True)
    return np.frombuffer(r.stdout, dtype="<f4").astype(np.float64).reshape(-1, 2)


def _music_loop(x, a, b, rate=MUSIC_SR, xf=1.0):
    """x[a:b] made to go round: the end's own continuation faded over the start, so playing on past the end
    into the start is the music going on from b into a. b is nudged (up to 25 ms) to where they line up best."""
    ia, ib = int(a * rate), int(b * rate)
    m = x.mean(axis=1)
    w = int(0.4 * rate)
    ref = m[ia:ia + w]
    best, sh = -1e18, 0
    for d in range(-int(0.025 * rate), int(0.025 * rate) + 1, 2):
        c = float(np.dot(ref, m[ib + d:ib + d + w]))
        if c > best:
            best, sh = c, d
    ib += sh
    n = int(xf * rate)
    y = x[ia:ib].copy()
    ramp = (0.5 - 0.5 * np.cos(np.linspace(0, np.pi, n)))[:, None]
    y[:n] = y[:n] * ramp + x[ib:ib + n] * (1.0 - ramp)
    return y


def _stereo_limit(x, ceil=0.97, release=0.08):
    peak = np.abs(x).max(axis=1)
    if peak.max() <= ceil:
        return x
    g = limit(peak, ceil, release) / np.maximum(peak, 1e-12)
    return x * g[:, None]


def apply_music(OUT, folder=None):
    folder = folder or os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "sounds", "el")
    done = []
    for name, (fn, a, b, db) in MUSIC.items():
        path = os.path.join(folder, fn)
        if not os.path.exists(path):
            continue
        x = decode2(path)
        x = x - x.mean(axis=0)
        if b is None:
            # from a (faded in over a second and a half) to the end of the piece's own fade
            e = np.abs(x).max(axis=1)
            on = np.nonzero(e > 10 ** (-50 / 20))[0]
            x = x[max(int(a * MUSIC_SR), on[0] - int(0.01 * MUSIC_SR)):on[-1] + 1].copy()
            k = int(0.5 * MUSIC_SR)
            x[-k:] *= np.linspace(1, 0, k)[:, None]
            if a > 0.0:
                k = int(1.5 * MUSIC_SR)
                x[:k] *= np.linspace(0, 1, k)[:, None]
        else:
            x = _music_loop(x, a, b)
        x = x * (10 ** (db / 20) / np.sqrt(np.mean(x ** 2)))
        x = _stereo_limit(x)
        OUT[name] = (x, MUSIC_SR, True)
        done.append(name)
    # (the old battle music's three layers, played together on a desktop, aren't wanted any more)
    if any(n.startswith("music_mix") for n in done):
        for n in ("music_drone", "music_drums", "music_strings"):
            OUT.pop(n, None)
    return done


def decode(path, rate=SR):
    r = subprocess.run(["ffmpeg", "-loglevel", "error", "-i", path, "-ac", "1", "-ar", str(rate), "-f", "f32le", "-"],
                       capture_output=True, check=True)
    return np.frombuffer(r.stdout, dtype="<f4").astype(np.float64)


def _env(x, win=0.005):
    w = max(1, int(win * SR))
    return np.sqrt(np.convolve(x * x, np.ones(w) / w, mode="same"))


def _first_loud(x, below_db=35.0):
    e = _env(x)
    on = np.nonzero(e > e.max() * 10 ** (-below_db / 20))[0]
    return max(0, (on[0] if len(on) else 0) - int(0.005 * SR))


def _fade(x, fin, fout):
    x = x.copy()
    ni, no = int(fin * SR), min(len(x), int(fout * SR))
    if ni > 1:
        x[:ni] *= np.sin(np.linspace(0, np.pi / 2, ni)) ** 2
    if no > 1:
        # a tail dies away rather than stopping: a cosine over the last part
        x[-no:] *= np.cos(np.linspace(0, np.pi / 2, no)) ** 2
    return x


def _loop(x, xf=0.3):
    """The last xf seconds crossfaded (equal power) into the first, then dropped: the end runs into the start."""
    n = int(xf * SR)
    head, tail = x[:n], x[-n:]
    a = np.sin(np.linspace(0, np.pi / 2, n))
    y = x[:-n].copy()
    y[:n] = head * a + tail * np.cos(np.linspace(0, np.pi / 2, n))
    return y


def _kweight(x):
    """roughly the K-weighting of loudness meters: the deep end counts for less, the presence range for
    more, as the ear hears it (a synthesized gun's low thump fills an RMS meter but not the ear)"""
    b, a = sg.butter(2, 100.0 / (SR / 2), btype="high")
    y = sg.lfilter(b, a, x)
    b, a = sg.butter(1, 1600.0 / (SR / 2), btype="high")
    return y + 0.58 * sg.lfilter(b, a, y)   # about +4 dB above 2 kHz


def loud(x, win=0.03):
    """the loudest 30 ms stretch (RMS, K-weighted): what the ear takes for how loud a short sound is"""
    x = _kweight(np.asarray(x, dtype=np.float64))
    w = int(win * SR)
    if len(x) <= w:
        return float(np.sqrt(np.mean(x * x)) + 1e-12)
    return float(np.sqrt(np.convolve(x * x, np.ones(w) / w, mode="valid").max()) + 1e-12)


def limit(x, ceil=0.97, release=0.05):
    """a peak limiter with 2 ms look-ahead, so a gunshot brought up to the old one's loudness does not clip"""
    from scipy.ndimage import minimum_filter1d
    need = np.minimum(1.0, ceil / (np.abs(x) + 1e-12))
    if need.min() >= 1.0:
        return x
    la = int(0.002 * SR)
    # look-ahead: the gain is already down when the peak arrives
    g = minimum_filter1d(need, size=2 * la + 1)
    # release: the gain comes back up smoothly
    k = np.exp(-1.0 / (release * SR))
    out = np.empty_like(g)
    cur = 1.0
    for i in range(len(g)):
        cur = g[i] if g[i] < cur else g[i] + (cur - g[i]) * k
        out[i] = cur
    return x * out


def match(x, old, passes=10, most_db=8.0, release=0.05):
    """Brought to the old sound's loudness, judged two ways: its loudest 30 ms (the hit) and its loudest
    300 ms (the hit and what rings after it), and never past either. A recording's crack is far sharper than
    its body, so bringing it up sends the crack into the limiter, which may hold it down by up to most_db; but
    the second measure stops the echo and the rumble behind it being raised with it, which would turn a
    battle's worth of shots into a roar."""
    t30, t300 = loud(old), loud(old, 0.3)
    y = x
    gain = 1.0
    for _ in range(passes):
        gain *= min(t30 / loud(y), t300 / loud(y, 0.3))
        y = limit(x * gain, release=release)
        if min(loud(y) / t30, loud(y, 0.3) / t300) >= 0.97 or gain * np.abs(x).max() > 0.97 * 10 ** (most_db / 20):
            break
    return y


def shape(name, x, s):
    if s.get("loop"):
        return _loop(x)
    if "min_cut" in s:
        a, b = int(s["min_cut"][0] * SR), int(s["min_cut"][1] * SR)
        st = a + int(np.argmin(_env(x)[a:b]))
    elif s.get("start", 0) == "auto":
        st = _first_loud(x, s.get("auto_db", 35.0))
    else:
        st = int(s.get("start", 0) * SR)
    x = x[st:st + int(s.get("len", len(x) / SR) * SR)]
    if "swell" in s:
        a, b = s["swell"]
        x = x * np.linspace(a, b, len(x)) ** 1.5
    return _fade(x, s.get("fin", 0.003), s.get("fout", 0.05))


def hp(x, f, order=2):
    b, a = sg.butter(order, f / (SR / 2), btype="high")
    return sg.lfilter(b, a, x)


def lp(x, f, order=2):
    b, a = sg.butter(order, f / (SR / 2))
    return sg.lfilter(b, a, x)


def apply(OUT, folder=None):
    folder = folder or os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "sounds", "el")
    if not os.path.isdir(folder):
        return []
    done = []
    for name, s in SPEC.items():
        path = os.path.join(folder, name + ".mp3")
        if not os.path.exists(path) or (name not in OUT and s.get("like") not in OUT):
            continue
        if name in OUT:
            old, rate, loop = OUT[name]
        else:
            # (a sound the synthesizer never made: as loud as another one, give or take)
            old = np.asarray(OUT[s["like"]][0]) * 10 ** (s.get("like_db", 0.0) / 20)
        x = shape(name, hp(decode(path), 30.0), s)
        # level: the loudest stretch matched for short sounds, the whole for a loop or a tune
        if s.get("loop") or name in ("win", "lose"):
            x = limit(x * np.sqrt(np.mean(np.asarray(old) ** 2)) / (np.sqrt(np.mean(x * x)) + 1e-12))
        else:
            # a gun, a blast or a stamp is limited harder and let go quicker, as game gunfire always is: a
            # recording's crack is six or eight times its body, the synthesized ones' two and a half
            hard = name.startswith("gun_") or name in ("boom", "far_boom", "slam", "rocket")
            x = match(x, np.asarray(old), most_db=12.0 if hard else 8.0, release=0.025 if hard else 0.05)
        rate = SR
        if s.get("rate"):
            # (a long loop that needs no top end, kept at a lower rate: half the size in the pack)
            from math import gcd
            rate = int(s["rate"])
            g = gcd(rate, SR)
            x = sg.resample_poly(x, rate // g, SR // g)
        OUT[name] = (x, rate, bool(s.get("loop", False)))
        done.append(name)
    # the slap back off a wall is the new rifle's own bang, dulled: an echo should sound like what made it
    if "gun_rifle" in done and "slap" in OUT:
        r = OUT["gun_rifle"][0]
        e = _fade(lp(r[:int(0.3 * SR)], 5000.0), 0.002, 0.15)
        OUT["slap"] = (match(e, np.asarray(OUT["slap"][0])), SR, False)
        done.append("slap")
    return done
