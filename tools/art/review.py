"""Local art QA. Capture raw metrics alongside the actual game renderer's frames."""
import argparse
import json
import os
from pathlib import Path
import shutil
import subprocess

ROOT = Path(__file__).resolve().parents[2]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("label")
    parser.add_argument("--godot", default=os.environ.get("GODOT", shutil.which("godot")))
    parser.add_argument("--course", type=int, default=0)
    parser.add_argument("--legacy", choices=["kart", "world", "both"])
    parser.add_argument("--quick", action="store_true")
    parser.add_argument("--views", action="store_true")
    parser.add_argument("--showcase", action="store_true", help="Use a lower camera and dark studio for matching the front art")
    parser.add_argument("--blink", action="store_true", help="Capture a closed-eye front frame")
    parser.add_argument("--chase", action="store_true", help="Capture the selected racer's in-game chase camera")
    parser.add_argument("--film", action="store_true", help="Save 210 untimed gameplay frames under test-output/film")
    parser.add_argument("--racer", type=int, default=0, choices=range(8))
    parser.add_argument("--repeats", type=int, default=1)
    args = parser.parse_args()
    if not args.godot:
        parser.error("Provide --godot or set GODOT")
    out = ROOT / "screenshots/studio" / args.label
    logs = ROOT / "docs/test-results/studio" / args.label
    home = ROOT / "test-output/art-home"
    for directory in (out, logs, home):
        directory.mkdir(parents=True, exist_ok=True)

    def run(script, name, *flags):
        command = [args.godot, "--path", str(ROOT / "game"), "--audio-driver", "Dummy",
                   "--disable-vsync", "--script", "res://tests/" + script + ".gd", "--", "--qa", *flags]
        if args.legacy:
            command.append("--legacy-art=" + args.legacy)
        proc = subprocess.run(command, capture_output=True, text=True, timeout=150,
                              env=dict(os.environ, HOME=str(home)))
        text = proc.stdout + proc.stderr
        (logs / (name + ".log")).write_text(text)
        if proc.returncode or "ERROR:" in text:
            raise RuntimeError(text[-2000:])
        return text

    if args.film:
        film = ROOT / "test-output/film" / args.label
        film.mkdir(parents=True, exist_ok=True)
        text = run("studio_drive", "drive", "--film=" + str(film), f"--course={args.course}")
        assert "FILM frames=210" in text and len(list(film.glob("*.png"))) == 210
        return

    if args.chase:
        image = out / "chase.png"
        command = [args.godot, "--path", str(ROOT / "game"), "--audio-driver", "Dummy",
                   "--resolution", "1280x800", "--", "--qa", "--qa-screen=race", "--qa-quit",
                   f"--qa-character={args.racer}", f"--qa-course={args.course}", "--qa-distance=76",
                   "--qa-output=" + str(image)]
        if args.legacy:
            command.append("--legacy-art=" + args.legacy)
        proc = subprocess.run(command, capture_output=True, text=True, timeout=90,
                              env=dict(os.environ, HOME=str(home)))
        text = proc.stdout + proc.stderr
        (logs / "chase.log").write_text(text)
        assert not proc.returncode and "ERROR:" not in text and image.is_file(), text
        assert f"QA_STATE racing screen=race mode=cats character={args.racer}" in text and "result=0" in text, text
        if not (args.views or args.showcase or args.blink):
            return
    if args.views or args.showcase or args.blink:
        flags = (["--showcase"] if args.showcase else []) + (["--blink"] if args.blink else [])
        run("studio_views", "views", "--folder=" + str(out), "--racer=" + str(args.racer), *flags)
        assert all((out / f"view_{i:02}.png").is_file() for i in range(1 if args.blink else 16))
        return

    rows = []
    for repeat in range(args.repeats):
        for quality in ([1] if args.quick else [1, 0, 2]):
            for players in ([1] if args.quick else [1, 2, 4]):
                name = f"q{quality}_{players}p_{repeat}"
                flags = [f"--players={players}", f"--quality={quality}", f"--course={args.course}"]
                if quality == 1 and not repeat:
                    folder = out if players == 1 else out / f"{players}p"
                    folder.mkdir(exist_ok=True)
                    flags.append("--folder=" + str(folder))
                text = run("studio_drive", name, *flags)
                row = json.loads(next(line[7:] for line in text.splitlines() if line.startswith("STUDIO ")))
                print(name, row, flush=True)
                assert row["frames"] >= 418 and row["samples"] == 360 and row["players"] == players
                assert row["distance"] > 200 and row["triangles"] > 0
                rows.append(row)
                (logs / "metrics.json").write_text(json.dumps(rows, indent=2) + "\n")


if __name__ == "__main__":
    main()
