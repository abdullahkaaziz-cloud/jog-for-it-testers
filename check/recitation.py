#!/usr/bin/env python3
"""The recitation the hifdh check plays in place of the microphone (Mishary Alafasy, from a public repository): 16 kHz mono,
16 bits, a file for each time listening starts.
  1.raw  78:1-13, then 78:14's first three words, and he stops
  2.raw  78:14-16
  3.raw  78:17's first four words, another word in place of the last, 12 s of silence, then 78:17 right
Usage: recitation.py OUTDIR"""
import array, os, shutil, subprocess, sys, tempfile, urllib.request, wave
URL = "https://raw.githubusercontent.com/QuranHub/quran-audio-hafs-alafasy/{commit}/verses/078{ayah:03}.mp3"
COMMIT, RATE = "778bf80a59c5edab7d6c122a55f83d7099b34563", 16000
CUT14, CUT17, WORD = 4.46, 3.76, (13, 1.47, 2.7)   # seconds into an ayah's file; WORD: (ayah, from, to)


def samples(ayah, box={}):
    if ayah not in box:
        with tempfile.TemporaryDirectory() as d:
            mp3, wav = f"{d}/a.mp3", f"{d}/a.wav"
            with urllib.request.urlopen(URL.format(commit=COMMIT, ayah=ayah), timeout=60) as r, open(mp3, "wb") as f: f.write(r.read())
            convert = ["afconvert", "-f", "WAVE", "-d", f"LEI16@{RATE}", "-c", "1", mp3, wav] if shutil.which("afconvert") else \
                      ["ffmpeg", "-v", "error", "-y", "-i", mp3, "-ac", "1", "-ar", str(RATE), wav]
            subprocess.run(convert, check=True)
            with wave.open(wav) as w: box[ayah] = array.array("h", w.readframes(w.getnframes()))
    return box[ayah]


def part(ayah, a=0.0, b=None): return samples(ayah)[int(a * RATE):None if b is None else int(b * RATE)]
def silence(s): return array.array("h", bytes(int(s * RATE) * 2))


def files():
    one = array.array("h")
    for ayah in range(1, 14): one += part(ayah)
    yield one + part(14, 0, CUT14)
    yield part(14) + part(15) + part(16)
    yield part(17, 0, CUT17) + part(*WORD) + silence(12) + part(17)


if __name__ == "__main__":
    os.makedirs(sys.argv[1], exist_ok=True)
    for i, f in enumerate(files(), 1):
        with open(f"{sys.argv[1]}/{i}.raw", "wb") as out: f.tofile(out)
        print(f"{i}.raw {len(f) / RATE:.1f} s")
