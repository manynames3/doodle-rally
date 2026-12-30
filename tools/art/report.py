"""Publish the two matched 3x3 matrices and isolated benchmark runs as local Markdown."""
import json
from pathlib import Path

DATA = Path(__file__).resolve().parents[2] / "docs/test-results/studio"
MODES = ["Smooth Motion", "Balanced", "Full Detail"]


def read(label):
    rows = json.loads((DATA / label / "metrics.json").read_text())
    keys = {(r["quality"],r["players"]):r for r in rows}
    if len(keys) != len(rows):
        raise ValueError("Use a single pass for each matched comparison")
    return keys


def table(header):
    return ["| " + " | ".join(header) + " |", "| " + " | ".join(["---"] + ["---:"]*(len(header)-1)) + " |"]


def row(parts):
    return "| " + " | ".join(map(str, parts)) + " |"


def main():
    old, new = read("before"), read("after")
    expected = {(q,p) for q in range(3) for p in (1,2,4)}
    assert set(old) == set(new) == expected
    first = ["# Desktop Dojo on Apple M5 Max", "",
             "Godot 4.7.2 • Forward+ • Metal • 1280 × 800 • eight racers • course 0",
             "", "Each pair reads **original → updated**. Values cover the whole window, including all active cameras. "
             "The timed drive begins at 40 m, advances 420 fixed 60 Hz steps and measures the last 360 intervals between rendered frames. "
             "Mesh counts are frame averages including shadows. The render scale stays at the preset value during QA. "
             "Each cell is one short local run. OS presentation and cache state affect these numbers. Small timing differences are inconclusive.",
             "", "## Race performance", ""]
    first += table(["Preset", "Players", "Median ms", "p95 ms", "Triangles", "Change", "Draw calls"])
    second = ["", "## Loading and scene complexity", "",
              "Load spans the ordinary race launch, including scene construction and scheduled frame waits. "
              "Material counts cover unique active geometry materials under the race root. Instances count placements inside MultiMeshes. "
              "Pipeline counts are deltas across mesh, surface, canvas, draw and specialization counters. "
              "They count compilation events. The test does not measure compiler duration. Warm-up includes the launch and first 60 frames.", ""]
    second += table(["Preset","P","Load ms","Nodes","Materials","Instances","Objects/frame","Warm pipelines","Race pipelines"])
    for key in sorted(expected):
        a, b = old[key], new[key]
        for col in ("course","distance","samples","scale"):
            assert a[col] == b[col], (key, col)
        for item in (a,b):
            assert item["frames"] >= 418 and item["triangles"] > 0
        def pair(col, fmt=","):
            return f"{a[col]:{fmt}} → {b[col]:{fmt}}"
        title = [MODES[key[0]],key[1]]
        first.append(row(title + [pair("median_ms",".2f"),pair("p95_ms",".2f"),pair("triangles"),
                                 f"{100*(b['triangles']/a['triangles']-1):+.1f}%",pair("draws")]))
        second.append(row(title + [pair("load_ms",".0f")] + [pair(c) for c in (
            "nodes","materials","instances","objects","warm_pipelines","race_pipelines")]))
    first.extend(["", "## What each change costs", "",
                  "Single-player Balanced uses the same drive and camera for each variant. "
                  "The original was captured before runtime changes. The two isolated passes use the corresponding legacy switch.", ""])
    first += table(["Variant","Median ms","p95 ms","Triangles","Draws","Materials","Load ms","Warm pipelines"])
    for label, caption in [("before","Original"), ("kart-only","Eight cats and karts"), ("world-only","Desktop scenery"),("after","Combined")]:
        r = read(label)[1,1]
        assert r["distance"] == old[1,1]["distance"]
        first.append(row([f"[{caption}]({label}/metrics.json)",r["median_ms"],r["p95_ms"],f"{r['triangles']:,}",
                          r["draws"],r["materials"],round(r["load_ms"]),r["warm_pipelines"]]))
    textures = []
    for label in ("before","after"):
        log = (DATA / f"materials-{label}.log").read_text()
        assert "STUDIO_ASSETS_PASS" in log
        textures.append(json.loads(log.split("MATERIAL_TEXTURES ")[1].splitlines()[0]))
    second += ["", "## Texture memory", "",
               "The Metal device-wide texture counter returned negative values. Raw values remain in the JSON logs and cannot be used as a VRAM total. "
               "A separate Metal run reads back unique 2D textures bound directly to world and kart geometry materials, including available mip levels. "
               "This excludes render targets, sky, UI and driver allocation overhead. The updated heads bind the existing menu art for views 00 and 08 of each driver. The engine shares these resources wherever the same image is loaded.", ""]
    for label, stats in zip(("before","after"), textures):
        second.append(f"- [{label.title()}](materials-{label}.log) · {stats['unique']} textures · {stats['mip_bytes']:,} bytes")
    second += ["","## Verification", "",
               "[Import and rig checks](import.log) · [Regression and collision log](regression.log) · [Roster render cases](roster-renders.log) · [Frame checks](frames.log) · [Packaged Mac](packaged.log) · [Interactive comparison](../../studio.html)", ""]
    (DATA / "report.md").write_text("\n".join(first+second))


if __name__ == "__main__":
    main()
