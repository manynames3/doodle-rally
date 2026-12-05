#!/usr/bin/env python3
"""Cut a store trailer from engine footage: Godot's movie mode renders each clip
at a fixed 30 fps (so a software renderer is fine), then ffmpeg adds title
cards and the race music. Linux: needs xvfb-run, a Vulkan driver and ffmpeg.

    python3 tools/make_trailer.py --godot /path/to/Godot --out store/trailer.mp4
"""
import argparse, os, subprocess, tempfile
from pathlib import Path
ROOT = Path(__file__).resolve().parents[1]
FONT = ROOT / "game/assets/fonts/Kalam-Bold.ttf"
# (caption, course, character, extra QA args)
CLIPS = [
    ("12 tracks · 4 cups", 1, 0, []),
    ("Drift, boost, and throw yarn", 5, 6, []),
    ("Desk-sized speedways", 3, 3, []),
    ("Couch split-screen", 4, 0, ["--qa-players=2"]),
    ("Neon nights", 8, 4, []),
    ("Beat your own ghost", 7, 2, ["--qa-trial"]),
]
parser = argparse.ArgumentParser()
parser.add_argument("--godot", required=True)
parser.add_argument("--out", default=str(ROOT / "store/trailer.mp4"))
parser.add_argument("--seconds", type=float, default=5.0, help="Length of each clip")
args = parser.parse_args()
work = Path(tempfile.mkdtemp(prefix="trailer-"))
parts = []
for index, (caption, course, character, extra) in enumerate(CLIPS):
    avi = work / f"clip{index}.avi"
    subprocess.run(["xvfb-run", "-a", "-s", "-screen 0 1920x1080x24", args.godot, "--path", str(ROOT / "game"),
        "--rendering-driver", "vulkan", "--audio-driver", "Dummy", "--resolution", "1280x800",
        # The frame cap ends a run even if the game fails before its QA quit.
        "--write-movie", str(avi), "--fixed-fps", "30", "--quit-after", "420", "--",
        "--qa", "--qa-screen=drive", "--qa-course=%d" % course, "--qa-character=%d" % character,
        "--qa-distance=%d" % (120 + index * 90), "--qa-trailer", "--qa-quit", *extra],
        check=True, capture_output=True, timeout=1800, env=dict(os.environ, HOME=str(work)))
    part = work / f"part{index}.mp4"
    text = caption.replace(":", r"\:")
    # Skip the first second (the pack settles), then caption the clip. Movie mode
    # writes the project's 1280x800 window size, so clips record at that size
    # (a 16:9 window crops the HUD in the written frames) and are fitted to 720p.
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-ss", "1.2", "-t", str(args.seconds), "-i", str(avi),
        "-vf", "scale=1280:720:force_original_aspect_ratio=decrease,pad=1280:720:(ow-iw)/2:(oh-ih)/2:color=0x14181c," + f"drawtext=fontfile={FONT}:text='{text}':fontsize=54:fontcolor=0xfff6dc:borderw=5:bordercolor=0x221814:x=(w-tw)/2:y=h-120:enable='between(t,0.3,{args.seconds - 0.3})',fade=in:0:8,fade=out:st={args.seconds - 0.27}:d=0.27",
        "-an", "-c:v", "libx264", "-preset", "veryfast", "-crf", "20", "-pix_fmt", "yuv420p", "-r", "30", str(part)], check=True)
    parts.append(part)
    print("clip", index, caption, flush=True)
# Title and end cards from the store capsule art.
for name, image, seconds in [("intro", "main_capsule.png", 2.5), ("outro", "header_capsule.png", 3.5)]:
    card = work / f"{name}.mp4"
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-loop", "1", "-t", str(seconds), "-i", str(ROOT / "store/capsules" / image),
        "-vf", f"scale=1280:720:force_original_aspect_ratio=increase,crop=1280:720,fade=in:0:10,fade=out:st={seconds - 0.4}:d=0.4" +
        (f",drawtext=fontfile={FONT}:text='Mac · Windows · Linux':fontsize=44:fontcolor=0xffcd59:borderw=4:bordercolor=0x221814:x=(w-tw)/2:y=h-110" if name == "outro" else ""),
        "-c:v", "libx264", "-preset", "veryfast", "-crf", "20", "-pix_fmt", "yuv420p", "-r", "30", str(card)], check=True)
    parts.insert(0, card) if name == "intro" else parts.append(card)
listing = work / "list.txt"
listing.write_text("".join(f"file '{p}'\n" for p in parts))
total = 2.5 + 3.5 + args.seconds * len(CLIPS)
subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "concat", "-safe", "0", "-i", str(listing),
    "-i", str(ROOT / "game/assets/music/sky.wav"), "-map", "0:v", "-map", "1:a",
    "-af", f"afade=in:0:d=0.5,afade=out:st={total - 1.5}:d=1.5", "-t", str(total),
    "-c:v", "copy", "-c:a", "aac", "-b:a", "160k", "-movflags", "+faststart", args.out], check=True)
print("wrote", args.out, f"{total:.1f}s")
