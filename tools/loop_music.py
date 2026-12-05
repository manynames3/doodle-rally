"""Cut a downloaded song into a seamless, bar-aligned race loop for the game.

usage: python3 tools/loop_music.py SOURCE.mp3 game/assets/music/NAME.wav

Finds the beat grid, skips the intro and any fade-out, picks the 32/48/64-bar
span (90-140 s) whose end best matches its start (chroma + loudness), crossfades
the bar after the end into the opening, and matches the loudness of the track
it replaces. Needs librosa + soundfile (pip install librosa soundfile).
"""
import sys
import numpy as np, librosa, soundfile as sf

RATE = 22050
XFADE = 0.9

src, dst = sys.argv[1], sys.argv[2]
old, _ = sf.read(dst)  # loudness reference: the track being replaced
target_rms = float(np.sqrt(np.mean(old ** 2)))

y, _ = librosa.load(src, sr=RATE, mono=False)
mono = librosa.to_mono(y)
tempo, beats = librosa.beat.beat_track(y=mono, sr=RATE, units="samples")
tempo = float(np.atleast_1d(tempo)[0])
bar = 4
# Loud enough to be past the intro and before the outro: 70% of the median frame energy.
rms = librosa.feature.rms(y=mono)[0]
loud = np.where(rms > 0.7 * np.median(rms))[0] * 512
first, last = loud[0], loud[-1]
chroma = librosa.feature.chroma_cqt(y=mono, sr=RATE, hop_length=512)

def window(sample, seconds=2.0):
    a = sample // 512
    b = a + int(seconds * RATE / 512)
    return np.concatenate([chroma[:, a:b].mean(axis=1), [rms[a:b].mean() * 10]])

best = None
for i in range(0, len(beats), bar):
    s = beats[i]
    if s < first or s > first + 30 * RATE:
        continue
    for n_bars in (32, 40, 48, 56, 64):
        j = i + n_bars * bar
        if j >= len(beats):
            continue
        e = beats[j]
        length = (e - s) / RATE
        if not 90 <= length <= 140 or e + XFADE * RATE > last:
            continue
        a, b = window(s), window(e)
        score = float(np.dot(a, b) / (np.linalg.norm(a) * np.linalg.norm(b) + 1e-9))
        if best is None or score > best[0]:
            best = (score, s, e, n_bars)
if best is None:
    sys.exit("no 90-140 s bar-aligned loop found")
score, s, e, n_bars = best
x = int(XFADE * RATE)
loop = y[:, s:e].copy()
fade = np.linspace(0.0, 1.0, x)
loop[:, :x] = loop[:, :x] * fade + y[:, e:e + x] * (1.0 - fade)  # the bar after the end flows into the start
loop *= target_rms / float(np.sqrt(np.mean(loop ** 2)))
peak = float(np.abs(loop).max())
if peak > 0.97:
    loop *= 0.97 / peak
sf.write(dst, loop.T, RATE, subtype="PCM_16")
seam = float(np.abs(loop[:, -1] - loop[:, 0]).max())
print(f"{dst}: {tempo:.0f} BPM, {n_bars} bars from {s / RATE:.1f}s, {loop.shape[1] / RATE:.1f}s loop, "
      f"match {score:.3f}, seam step {seam:.3f}, rms {target_rms:.3f}")
