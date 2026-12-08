import argparse
from datetime import datetime, timezone
import json
import os
from pathlib import Path
import plistlib
import re
import shutil
import sys
from zipfile import ZipFile


BUNDLE_ID = "cz.simek.tachosmirak"
ASSETS = Path("TachoSpy/Assets.xcassets")


def version_tuple(version):
    if not re.fullmatch(r"[0-9]+\.[0-9]+\.[0-9]+", version):
        raise ValueError(f"Expected a three-part iOS version, got {version!r}")
    return tuple(map(int, version.split(".")))


def set_build_versions():
    settings = next(
        entry["buildSettings"] for entry in json.load(sys.stdin)
        if entry["buildSettings"].get("PRODUCT_BUNDLE_IDENTIFIER") == BUNDLE_ID
    )
    major, minor, patch = version_tuple(settings["MARKETING_VERSION"])
    run_number = int(os.environ["GITHUB_RUN_NUMBER"])
    print(f"APP_VERSION={major}.{minor}.{patch + run_number}")
    print(f"APP_BUILD={1 + run_number}")


def read_app(ipa):
    with ZipFile(ipa) as archive:
        paths = [
            path for path in archive.namelist()
            if re.fullmatch(r"Payload/[^/]+\.app/Info\.plist", path)
        ]
        if len(paths) != 1:
            raise ValueError("The IPA must contain exactly one application Info.plist")
        return plistlib.loads(archive.read(paths[0]))


def generate_source(directory):
    ipa = directory / "TachoSpy.ipa"
    app = read_app(ipa)
    if app["CFBundleIdentifier"] != BUNDLE_ID:
        raise ValueError(f"Unexpected Bundle ID: {app['CFBundleIdentifier']}")
    for key, setting in (
        ("CFBundleShortVersionString", "APP_VERSION"),
        ("CFBundleVersion", "APP_BUILD"),
    ):
        if app[key] != os.environ[setting]:
            raise ValueError(f"The built IPA has an unexpected {key}: {app[key]}")

    icon_name = app["CFBundleIcons"]["CFBundlePrimaryIcon"]["CFBundleIconName"]
    icon_set = ASSETS / f"{icon_name}.appiconset"
    icons = json.loads((icon_set / "Contents.json").read_text())["images"]
    icon = next(item["filename"] for item in icons if not item.get("appearances"))
    shutil.copyfile(icon_set / icon, directory / "icon.png")

    repo = f"{os.environ['GITHUB_SERVER_URL']}/{os.environ['GITHUB_REPOSITORY']}"
    release = f"{repo}/releases/download/ios-{os.environ['GITHUB_RUN_NUMBER']}"
    version = {
        "version": app["CFBundleShortVersionString"],
        "buildVersion": app["CFBundleVersion"],
        "date": datetime.now(timezone.utc).isoformat(timespec="seconds"),
        "downloadURL": f"{release}/TachoSpy.ipa",
        "size": ipa.stat().st_size,
        "minOSVersion": app["MinimumOSVersion"],
    }
    source = {
        "name": "TachoSpy",
        "identifier": f"{BUNDLE_ID}.source",
        "sourceURL": f"{repo}/releases/latest/download/source.json",
        "apps": [{
            "name": app.get("CFBundleDisplayName", app["CFBundleName"]),
            "bundleIdentifier": app["CFBundleIdentifier"],
            "developerName": "Tomáš Šimek",
            "localizedDescription": "Osobní deník jízd autem. Historie zůstává v telefonu.",
            "iconURL": f"{release}/icon.png",
            "versions": [version],
        }],
        "news": [],
    }
    (directory / "source.json").write_text(
        json.dumps(source, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
    )


def source_version(source):
    return json.loads(source.read_text(encoding="utf-8"))["apps"][0]["versions"][0]


def check_newer(previous, current):
    previous, current = source_version(previous), source_version(current)
    if (
        version_tuple(current["version"]) <= version_tuple(previous["version"])
        or int(current["buildVersion"]) <= int(previous["buildVersion"])
    ):
        raise ValueError("The release must increase both the app version and build number")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    commands = parser.add_subparsers(dest="command", required=True)
    commands.add_parser("version")
    commands.add_parser("source").add_argument("directory", type=Path)
    check = commands.add_parser("check-newer")
    check.add_argument("previous", type=Path)
    check.add_argument("current", type=Path)
    args = parser.parse_args()
    if args.command == "version":
        set_build_versions()
    elif args.command == "source":
        generate_source(args.directory)
    else:
        check_newer(args.previous, args.current)
