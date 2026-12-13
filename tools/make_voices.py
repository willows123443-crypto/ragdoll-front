"""Builds sounds/voices.pak: the soldiers' shouts, the radio and the battle announcer, made with ElevenLabs.

usage: python3 tools/make_voices.py CLIPS_DIR

CLIPS_DIR holds one folder per voice (jacob, vane: Alpha; jase, peter: Bravo; maurice, danny: Charlie,
Australians; paisley, jamie: Delta, Scots; russel, connery: the militia; atlas: the announcer; radio_alpha,
radio_bravo, radio_mil: what the commander hears on the set),
each with the lines cut from its takes as WAVs and an index.json (the line as the game shows it ->
{"clip", "text", "dur"}). The takes were spoken by ElevenLabs voices (Eleven v4) from scripts of the lines
the game actually shouts most, counted over four battles; they are cut at the pauses between lines. Each
squad voice also has its talk: ten quiet-time exchanges ("T|3a" is said by the first voice of a side, "T|3b"
the answer by the second) and the sergeant's replies to the player ("C|sq2" "Second squad.", "C|move#1"...).
The pack's "texts" map (voice -> key -> words) gives the words of every line whose key is not its own
words, for the subtitles. (The
takes and the cut lines are not kept in the repository: 22 MB and 77 MB. Only the pack is.)

Each line is cleaned (low rumble off, level evened to the others), and the lines an officer or a radio
operator passes on over the radio ("Command says push!", "Requesting support!") get a second copy that
sounds as if it came over a field set: squeezed into the telephone band, overdriven a little, with a hiss
under it and a squelch at each end. The radio chatter is all like that. Each line is its own small MP3
(16 kHz, mono, 24 kbps): a browser turns every sound it plays into raw samples, so one long stream per
voice would take hundreds of megabytes; this way only the lines that are spoken are ever unpacked.

voices.pak: "THV1", u32 index length, the index (JSON), then the MP3s back to back.
"""
import json, os, struct, subprocess, sys, tempfile, wave
import numpy as np
import scipy.signal as sg

SR = 32000
OUT_SR = 16000
STYLES = {"alpha": ["jacob", "vane"], "bravo": ["jase", "peter"], "mil": ["russel", "connery"],
          "charlie": ["maurice", "danny"], "delta": ["paisley", "jamie"]}
RADIO_VOICES = {"alpha": "radio_alpha", "bravo": "radio_bravo", "mil": "radio_mil"}
# the pilots on the radio (P| lines) and the officer giving your orders (O| lines), by side
PILOTS = {"alpha": "christian", "charlie": "christian", "bravo": "edward", "delta": "edward"}
OFFICERS = {"alpha": "tommy", "charlie": "tommy", "bravo": "steve", "delta": "steve", "mil": "connery"}
# a soldier's name in a line ("Grant's hit!") is heard as his side's man-down call
MANDOWN = {"alpha": "Man down!", "bravo": "We've got a casualty!", "mil": "Brother down!",
           "charlie": "Man down!", "delta": "We've got a casualty!"}
# passed on over the set when an officer or a radio operator says them
RADIO_LINES = ["Command says push!", "Orders are to attack!", "Requesting support!", "We're getting hammered, send help!",
               "We need help here!", "Nobody falls back!", "Dig in, we hold here!", "Hold this position!", "Fall back to the line!",
               "Shot over!", "Firing for effect!", "Go firm, hold here!", "Withdraw! Pull back to the line!", "Too many of them, fall back!",
               "This is our ground, hold it!", "We hold this street!", "Attack! Everyone forward!", "We push now!", "Now we hit them! Go!"]


def read_wav(path):
    with wave.open(path) as w:
        return np.frombuffer(w.readframes(w.getnframes()), dtype="<i2").astype(np.float64) / 32000.0


def bp(x, lo, hi, order=4):
    sos = sg.butter(order, [lo / (SR / 2), hi / (SR / 2)], btype="band", output="sos")
    return sg.sosfilt(sos, x)


def hp(x, f):
    sos = sg.butter(2, f / (SR / 2), btype="high", output="sos")
    return sg.sosfilt(sos, x)


def level(x, target_db=-17.0, peak=0.89):
    """the voiced part (frames within 25 dB of the loudest) brought to target_db RMS, peaks held under peak"""
    h = int(0.02 * SR)
    n = max(1, len(x) // h)
    e = np.sqrt(np.mean(x[:n * h].reshape(n, h) ** 2, axis=1)) + 1e-9
    voiced = e[e > e.max() * 10 ** (-25 / 20)]
    rms = np.sqrt(np.mean(voiced ** 2))
    y = x * (10 ** (target_db / 20) / rms)
    pk = np.abs(y).max()
    if pk > peak:
        # soft knee: only the loudest few peaks are bent, the body keeps its level
        y = np.where(np.abs(y) > peak * 0.8, np.sign(y) * (peak * 0.8 + (peak * 0.2) * np.tanh((np.abs(y) - peak * 0.8) / (peak * 0.2))), y)
    return y


def radio(x, rng):
    """as heard over a field set: telephone band, a little overdrive, hiss under it, a squelch either end"""
    y = bp(x, 380.0, 2900.0)
    y = np.tanh(y * 3.2 / (np.abs(y).max() + 1e-9)) * 0.7
    y = bp(y, 320.0, 3300.0, 2)
    hiss = bp(rng.standard_normal(len(y)), 900.0, 3200.0, 2) * 0.018
    y = y + hiss
    on = bp(rng.standard_normal(int(0.06 * SR)), 1200.0, 3600.0, 2) * 0.16 * np.linspace(1.0, 0.3, int(0.06 * SR))
    off_n = int(0.16 * SR)
    off = bp(rng.standard_normal(off_n), 1000.0, 3400.0, 2) * 0.2 * np.linspace(1.0, 0.0, off_n) ** 1.5
    return np.concatenate([on, y, off])


def intercom(x, rng):
    """a tank's intercom heard from outside the hull: narrower and drier than the field set, no squelch"""
    y = bp(x, 300.0, 3400.0)
    y = np.tanh(y * 2.2 / (np.abs(y).max() + 1e-9)) * 0.75
    y = bp(y, 260.0, 3600.0, 2)
    return y + bp(rng.standard_normal(len(y)), 700.0, 3000.0, 2) * 0.008


def mp3(x):
    """one line as a small MP3 (16 kHz mono, 24 kbps), and its length in seconds as played"""
    with tempfile.NamedTemporaryFile(suffix=".wav", delete=False) as t:
        path = t.name
    with wave.open(path, "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes((np.clip(x, -1, 1) * 32000).astype("<i2").tobytes())
    r = subprocess.run(["ffmpeg", "-loglevel", "error", "-i", path, "-ar", str(OUT_SR), "-ac", "1", "-c:a", "libmp3lame",
                        "-b:a", "24k", "-write_xing", "0", "-id3v2_version", "0", "-f", "mp3", "-"], capture_output=True, check=True)
    os.unlink(path)
    return r.stdout


def main():
    src = sys.argv[1]
    rng = np.random.default_rng(7)
    data = bytearray()
    lines = {}
    texts = {}
    count = 0
    for voice in sorted(os.listdir(src)):
        d = os.path.join(src, voice)
        if not os.path.isdir(d):
            continue
        idx = json.load(open(os.path.join(d, "index.json")))
        is_radio = voice.startswith("radio_")
        tgt = -15.0 if voice == "atlas" else -17.0
        out = {}
        for key, e in idx.items():
            if e["text"] != key:
                texts.setdefault(voice, {})[key] = e["text"]
            x = hp(read_wav(os.path.join(d, e["clip"] + ".wav")), 90.0)
            # (tank crews over the intercom, pilots over the radio)
            if key.startswith("K|"):
                x = intercom(x, rng)
            elif key.startswith("P|"):
                x = radio(x, rng)
            versions = [(key, radio(x, rng) if is_radio else x)]
            if not is_radio and key in RADIO_LINES:
                versions.append(("R|" + key, radio(x, rng)))
            for k, y in versions:
                b = mp3(level(y, tgt))
                out[k] = [len(data), len(b), round(len(y) / SR, 3)]
                data += b
                count += 1
        lines[voice] = out
    index = {"lines": lines, "styles": STYLES, "radio": RADIO_VOICES, "mandown": MANDOWN, "rate": OUT_SR, "texts": texts,
             "pilots": PILOTS, "officers": OFFICERS}
    js = json.dumps(index, separators=(",", ":")).encode()
    root = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
    with open(os.path.join(root, "sounds", "voices.pak"), "wb") as f:
        f.write(b"THV1" + struct.pack("<I", len(js)) + js + bytes(data))
    print("voices.pak: %d clips, %d voices, %.1f MB" % (count, len(lines), (len(js) + len(data)) / 1e6))


if __name__ == "__main__":
    main()
