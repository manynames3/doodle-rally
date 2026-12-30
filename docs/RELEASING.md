# Releasing

## Publish a version

1. Merge to `main` with the version already set in `game/project.godot`, `game/export_presets.cfg`, `game/scripts/main.gd`, `tools/export_mac.py` and `tools/test_release.py`.
2. Push a tag such as `v1.5.0`.
3. The **Mac build** workflow exports the Universal app and attaches its ZIP to the GitHub Release. The **Linux and Windows builds** workflow exports both, smoke tests them and attaches a `.tar.gz` and a `.zip` to the same release.

Every push also runs the **Tests** workflow: the seven functional suites, the collision replays, and a Forward+ render smoke test on a software Vulkan driver.

## Notarization (optional, not yet exercised)

Without these secrets the app is ad-hoc signed, and players must approve it under System Settings → Privacy & Security the first time. With them, the Mac build signs with your Developer ID, notarizes with Apple and staples the ticket. This path has never run; expect to adjust it on first use.

Add these repository secrets under Settings → Secrets and variables → Actions:

| Secret | Value |
| --- | --- |
| `MACOS_CERT_P12` | Base64 of your exported **Developer ID Application** certificate and key (`base64 -i cert.p12`) |
| `MACOS_CERT_PASSWORD` | The password you set when exporting the `.p12` |
| `MACOS_SIGN_IDENTITY` | The identity name, for example `Developer ID Application: Your Name (TEAMID)` |
| `APPLE_ID` | The Apple ID email of the developer account |
| `APPLE_TEAM_ID` | The ten-character team ID |
| `APPLE_APP_PASSWORD` | An app-specific password created at account.apple.com |

## Before tagging

- Play at least one cup on a physical Mac.
- Run `python3 tools/test_release.py` against the exported app for the native Metal cases and captures.
- Review the repository `LICENSE` and the bundled third-party notices in `docs/licenses/`.

## Apple TestFlight

The Mac and universal iPhone/iPad targets share `games.doodlerally.catracers`. GitHub's ad hoc Mac ZIP stays separate from the sandboxed Mac TestFlight archive. The desktop tag workflow does not upload to Apple.

Use Xcode, XcodeGen, FFmpeg and Godot 4.7.2 with its macOS and iOS templates. Set `DEVELOPMENT_TEAM` to the authorized Apple team ID and `GODOT` to the editor executable. Sign in to the team in Xcode. The Mac target uses the verified desktop export from `tools/export_mac.py`.

```sh
python3 tools/apple/prepare.py mac
python3 tools/apple/prepare.py ios
"$GODOT" --headless --path game --script res://tests/test_touch.gd -- --qa --qa-touch
export RALLY_BUNDLE="$PWD/builds/Doodle Rally 1.7.0.app"
cd builds/apple
xcodebuild -project DoodleRally.xcodeproj -scheme DoodleRally -configuration Release \
  -destination 'generic/platform=macOS' -archivePath "$PWD/RallyClub-Mac.xcarchive" \
  -allowProvisioningUpdates DEVELOPMENT_TEAM="$DEVELOPMENT_TEAM" RALLY_BUNDLE="$RALLY_BUNDLE" archive
xcodebuild -project ios/DoodleRally.xcodeproj -scheme DoodleRally -configuration Release \
  -destination 'generic/platform=iOS' -archivePath "$PWD/RallyClub-iOS.xcarchive" \
  -allowProvisioningUpdates DEVELOPMENT_TEAM="$DEVELOPMENT_TEAM" \
  CODE_SIGN_STYLE=Automatic CODE_SIGN_IDENTITY="Apple Development" archive
```

Confirm the release version, build number and App Store Connect record for both platforms before uploading. Use `export.plist` for local distribution checks. Use `upload.plist` for an authorized upload, once per platform. The following example exports locally.

```sh
platform=iOS
xcodebuild -exportArchive -archivePath "$PWD/RallyClub-$platform.xcarchive" \
  -exportPath "$PWD/$platform-distribution" -exportOptionsPlist export.plist -allowProvisioningUpdates
```

Verify processing and tester availability in App Store Connect. Keep team-specific files, profiles, credentials, archives and signed packages out of Git.
