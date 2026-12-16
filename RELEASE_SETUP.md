# Making a release

A release of this fork is built on a Mac and published with the GitHub CLI. It's signed with a self-signed certificate, not with a Developer ID, so Apple doesn't notarize it. The release notes tell users how to open it anyway.

## What you need

- Xcode 27 or later.
- The GitHub CLI (`gh`), signed in with write access to videlov/Flycut.
- A code signing certificate named "Local Code Signing" in the login keychain. Without it, the build script signs the app ad hoc, and macOS then asks users for the Accessibility permission again after each update.

## Steps

1. Set the version, such as 2.0.1: `MARKETING_VERSION` in `Flycut.xcodeproj/project.pbxproj`, which sets it twice. In CHANGELOG.md, rename "Unreleased" to the version and date. Commit and push.
2. Build the app and check its signature:
   ```
   ./scripts/build-apple-silicon.sh
   codesign --verify --deep --strict ._build/Release/Flycut.app
   ```
   The script signs the app with `FlycutDeveloperID.entitlements`: no sandbox and no iCloud.
3. Test the build, then zip it:
   ```
   ditto -c -k --keepParent ._build/Release/Flycut.app Flycut-2.0.1-arm64.zip
   ```
4. Write the release notes, in the parts that v2.0.0 has: New, Fixed, Removed, Install or update, and Coming from Flycut 1. Take the changes from CHANGELOG.md.
5. Publish the release, with the tag on the commit that you built:
   ```
   gh release create v2.0.1 Flycut-2.0.1-arm64.zip -R videlov/Flycut \
     --target <commit> --title "Flycut 2.0.1" --notes-file notes.md
   ```
6. Download the zip from the release, unzip it, and check the app with `codesign --verify --deep --strict`.

## The release workflow

`.github/workflows/release.yml` comes from the original Flycut. It runs when a `v*` tag is pushed, so also when `gh release create` makes the tag. It then fails, because GitHub's macOS runners have Xcode 26 and this fork needs the macOS 27 SDK of Xcode 27. The release that `gh` made isn't affected.

The original Flycut's releases work differently: that workflow builds, signs with a Developer ID, notarizes and publishes a DMG. Its setup is in the original's [RELEASE_SETUP.md](https://github.com/TermiT/Flycut/blob/master/RELEASE_SETUP.md).
