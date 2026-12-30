"""Offline Sculta → Angelo → Godot build. Preserve edited sources by default."""
import argparse
import json
import os
from pathlib import Path
import shutil
import struct
import subprocess
import sys

from sculta_parts import DRIVERS, FAMILIES, KITS, ROOT

PRODUCTION = [*DRIVERS, *KITS]
CACHE = ROOT / "test-output"
RUNTIME = ROOT / "game/assets/studio"


def inspect(path):
    with path.open("rb") as fp:
        signature, version, size, length, kind = struct.unpack("<4sIIII", fp.read(20))
        if signature != b"glTF" or version != 2 or size != path.stat().st_size or kind != 0x4E4F534A:
            raise ValueError(f"Invalid GLB header in {path}")
        data = json.loads(fp.read(length))
    if data.get("images") or any("uri" in item for item in data["buffers"]):
        raise ValueError(f"Unexpected texture or external asset in {path}")
    parts = [prim for mesh in data["meshes"] for prim in mesh["primitives"]]
    tris = sum(data["accessors"][prim["indices"]]["count"] // 3 for prim in parts)
    if path.stem in KITS:
        if len(parts) != 1 or "COLOR_0" not in parts[0]["attributes"]:
            raise ValueError(f"{path.name} needs one vertex-painted surface")
    else:
        names = {node.get("name") for node in data["nodes"]}
        anchors = {"SculptedFace", "Suspension", "CatDriver", "FluffyTail", "SteeringWheel",
                   "FrontL", "FrontR", "RearL", "RearR", "BlinkLeft", "BlinkRight", "EarLeft", "EarRight"}
        if anchors - names:
            raise ValueError(f"Missing animated links {anchors - names}")
        if path.stem in DRIVERS:
            mapped = [node for node in data["nodes"] if node.get("name", "").endswith(("_portrait","_iris"))]
            if len(mapped) != 5:
                raise ValueError(f"{path.name} needs a head, two ears and two eyes")
            for node in mapped:
                for part in data["meshes"][node["mesh"]]["primitives"]:
                    if {"TEXCOORD_0", "TEXCOORD_1", "COLOR_0"} - part["attributes"].keys():
                        raise ValueError(f"Missing portrait mapping on {node['name']} in {path.name}")
        tail = next(node for node in data["nodes"] if node.get("name") == "FluffyTail")
        if path.stem in DRIVERS and (tail.get("children") or "mesh" in tail):
            raise ValueError(f"Tail must stay out of the seated race model in {path.name}")
    return dict(triangles=tris, primitives=len(parts), materials=len(data["materials"]), bytes=size)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("assets", nargs="*", default=PRODUCTION)
    parser.add_argument("--source", choices=("blend", "sculta", "generate", "check"), default="blend",
                        help="sculta rebuilds .blend files, generate also rewrites .sculta sources")
    parser.add_argument("--godot", default=os.getenv("GODOT", shutil.which("godot")))
    parser.add_argument("--angelo", default=os.getenv("ANGELO", "/Applications/Angelo.app/Contents/MacOS/Angelo"))
    parser.add_argument("--stage", action="store_true", help="Keep GLBs outside the game and skip Godot import")
    args = parser.parse_args()
    if any(name not in KITS and name not in FAMILIES for name in args.assets):
        parser.error("Choose a project kit or kart family")
    if not args.stage and not args.godot:
        parser.error("Set GODOT or pass --godot")
    staged = CACHE / "staged"
    staged.mkdir(parents=True, exist_ok=True)
    home = CACHE / "art-home"
    (home / ".thumbnails/large").mkdir(parents=True, exist_ok=True)
    env = dict(os.environ, HOME=str(home))
    if args.source != "check":
        if args.source != "blend":
            keep = ["--existing"] if args.source == "sculta" else []
            subprocess.run([sys.executable, "tools/art/sculta_parts.py", *keep, *args.assets], cwd=ROOT, check=True)
        flags = ["--from-blend"] if args.source == "blend" else []
        subprocess.run([args.angelo, "-b", "--factory-startup", "--python-exit-code", "1", "--python",
                        "tools/art/angelo.py", "--", "--output", staged, *flags, *args.assets],
                       cwd=ROOT, env=env, check=True)
    folder = RUNTIME if args.source == "check" else staged
    report = {name: inspect(folder / (name + ".glb")) for name in args.assets}
    print(json.dumps(report, indent=2), flush=True)
    if args.stage:
        return
    if args.source != "check":
        for name in args.assets:
            shutil.copyfile(staged / (name + ".glb"), RUNTIME / (name + ".glb"))
    for command in (["--headless", "--import"],
                    ["--headless", "--script", "res://tests/studio_assets.gd", "--quit-after", "150", "--", "--qa"]):
        result = subprocess.run([args.godot, "--path", ROOT / "game", *command], env=env,
                                capture_output=True, text=True, timeout=180)
        log = result.stdout + result.stderr
        if result.returncode or "ERROR:" in log or ("--script" in command and "STUDIO_ASSETS_PASS" not in log):
            raise RuntimeError(log[-4000:])
        if "--script" in command:
            print(result.stdout)


if __name__ == "__main__":
    main()
