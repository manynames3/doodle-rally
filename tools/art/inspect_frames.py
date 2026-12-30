"""Read-only checks for the local studio gallery. Requires FFmpeg for PNG decoding."""
import hashlib
from pathlib import Path
import struct
import subprocess

from sculta_parts import DRIVERS

ROOT = Path(__file__).resolve().parents[2]
SHOTS = ROOT / "screenshots/studio"


def sample(path, width, height):
    with path.open("rb") as fp:
        header = fp.read(24)
    assert header[:8] == b"\x89PNG\r\n\x1a\n", path
    assert struct.unpack(">II",header[16:24]) == (width,height), path
    data = subprocess.check_output(["ffmpeg","-v","error","-i",path,"-frames:v","1","-vf",
                                    "scale=128:80:flags=area,format=gray","-f","rawvideo","-"])
    assert len(data) == 128 * 80 and max(data)-min(data) > 70, f"Blank or low contrast frame {path}"
    return data


def main():
    for name in DRIVERS:
        angles = []
        for folder in ("reference", "original", "roster", "display"):
            ref = folder == "reference"
            base = (ROOT / "game/assets/characters/turntable" if ref else SHOTS / folder) / name
            size = 1024 if ref else 768
            hashes = []
            for index in range(16):
                path = base / f"view_{index:02}.png"
                data = sample(path, size, size)
                hashes.append(hashlib.sha256(data).digest())
                if not ref:
                    # Both studio cameras should leave a clear strip above the ears or halo.
                    assert max(data[:128])-min(data[:128]) < 15, f"Check crown framing in {path}"
            assert len(set(hashes)) == 16, f"Repeated frame in {base}"
            if folder in ('original','roster'):
                hashes.append(hashlib.sha256(sample(base / "chase.png",1280,800)).digest())
            angles.append(hashes)
        assert all(a != b for a,b in zip(angles[1],angles[2])), f"Unchanged model or race in {name}"
        assert all(a != b for a,b in zip(angles[2],angles[3])), f"Repeated studio rig for {name}"
        print(name, "16 illustrated, 16 original, 16 matched, 16 front-lit views and two chase images")
    for frame in ("gate", "pit", "drift", "turn", "run", "2p/run", "4p/run"):
        groups = ["before","after"] if "/" in frame else ["before","after","kart-only","world-only"]
        images = [sample(SHOTS / group / (frame+".png"),1280,800) for group in groups]
        assert len(set(images)) == len(images), f"Unchanged {frame} capture, check legacy switches"
        change = sum(abs(a-b) for a,b in zip(*images[:2]))/len(images[0])
        print(frame, "mean absolute luminance difference", round(change,2))
    for scene in ("beacon","wharf","alpine"):
        sample(SHOTS / "themes" / (scene+".png"),1280,800)
    print("The image checks passed. Review silhouette, contact, motion and landmark legibility in docs/studio.html.")


if __name__ == "__main__":
    main()
