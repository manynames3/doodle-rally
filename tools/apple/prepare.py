"""Stage Apple release projects under builds/ without changing the desktop releases."""
from pathlib import Path
import argparse
import os
import plistlib
import shutil
import subprocess
import tempfile

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
OUT = ROOT / "builds" / "apple"
GAME = ROOT / "game"
VERSION = next(line.split('"')[1] for line in (GAME / "project.godot").read_text().splitlines()
               if line.startswith("config/version="))


def run(*cmd, cwd=ROOT):
    subprocess.run(cmd, cwd=cwd, check=True)


def prepare_ios(godot, team, source):
    # Godot requires the Apple team even when exporting only the Xcode project.
    # Keep the local value in the ignored staging copy.
    shutil.copytree(GAME, source, ignore=shutil.ignore_patterns(".godot", ".DS_Store"))
    preset = source / "export_presets.cfg"
    preset.write_text(preset.read_text().replace('application/app_store_team_id=""',
                                                 f'application/app_store_team_id="{team}"'))
    ios = OUT / "ios"
    ios.mkdir(exist_ok=True)
    run(godot, "--headless", "--path", source, "--import")
    run(godot, "--headless", "--path", source, "--export-release", "iOS", ios / "DoodleRally.ipa")
    app = ios / "DoodleRally"
    plist = app / "DoodleRally-Info.plist"
    info = plistlib.loads(plist.read_bytes())
    for suffix in ("", "~ipad"):
        info["UISupportedInterfaceOrientations" + suffix] = [
            "UIInterfaceOrientationLandscapeLeft", "UIInterfaceOrientationLandscapeRight"]
    for key in ("NSCameraUsageDescription", "NSMicrophoneUsageDescription", "NSPhotoLibraryUsageDescription"):
        if not info.get(key):
            info.pop(key, None)
    plist.write_bytes(plistlib.dumps(info))
    # App Store app icons must be opaque RGB.
    for icon in (app / "Images.xcassets" / "AppIcon.appiconset").glob("*.png"):
        rgb = OUT / "icon-rgb.png"
        run("ffmpeg", "-loglevel", "error", "-y", "-i", icon, "-vf", "format=rgb24",
            "-frames:v", "1", rgb)
        rgb.replace(icon)
    # Bundle attribution notices alongside the rest of the game resources.
    project = ios / "DoodleRally.xcodeproj" / "project.pbxproj"
    text = project.read_text()
    anchor = "/* Begin PBXFileReference section */"
    assert anchor in text and '/* PrivacyInfo.xcprivacy in Resources */,' in text
    shutil.copytree(ROOT / "docs" / "licenses", ios / "Licenses", dirs_exist_ok=True)
    text = text.replace(anchor, anchor + '\n\t\tBA0000000000000000000001 = {isa = PBXFileReference; lastKnownFileType = folder; path = Licenses; sourceTree = SOURCE_ROOT; };')
    anchor = "/* Begin PBXBuildFile section */"
    text = text.replace(anchor, anchor + '\n\t\tBA0000000000000000000002 = {isa = PBXBuildFile; fileRef = BA0000000000000000000001; };')
    anchor = "/* PrivacyInfo.xcprivacy in Resources */,"
    project.write_text(text.replace(anchor, anchor + '\n\t\t\t\tBA0000000000000000000002,', 1))


def prepare_mac():
    app = ROOT / "builds" / f"Doodle Rally {VERSION}.app"
    run("codesign", "--verify", "--deep", "--strict", app)
    info = plistlib.loads((app / "Contents/Info.plist").read_bytes())
    assert info["CFBundleIdentifier"] == "games.doodlerally.catracers"
    assert info["CFBundleShortVersionString"] == VERSION
    for key in list(info):
        if key.startswith("DT") or key == "CFBundleSignature":
            info.pop(key)
    info.update(CFBundleName="Doodle Rally", CFBundleExecutable="$(EXECUTABLE_NAME)",
                CFBundleIdentifier="$(PRODUCT_BUNDLE_IDENTIFIER)", ITSAppUsesNonExemptEncryption=False)
    (OUT / "Game.plist").write_bytes(plistlib.dumps(info))
    shutil.copyfile(HERE / "Sandbox.entitlements", OUT / "Sandbox.entitlements")
    shutil.copyfile(HERE / "mac.yml", OUT / "project.yml")
    run("xcodegen", "generate", "--spec", "project.yml", cwd=OUT)


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("platform", choices=["ios", "mac"])
    args = parser.parse_args()
    team = os.environ["DEVELOPMENT_TEAM"]
    if not (len(team) == 10 and team.isalnum()):
        parser.error("Use your 10-character Apple development team ID.")
    OUT.mkdir(parents=True, exist_ok=True)
    if args.platform == "ios":
        with tempfile.TemporaryDirectory(dir=OUT) as stage:
            prepare_ios(os.environ.get("GODOT", "godot"), team, Path(stage) / "source")
    else:
        prepare_mac()
    for dest in ("upload", "export"):
        opts = dict(destination=dest, method="app-store-connect", signingStyle="automatic",
                    teamID=team, manageAppVersionAndBuildNumber=False, uploadSymbols=False)
        (OUT / (dest + ".plist")).write_bytes(plistlib.dumps(opts))
