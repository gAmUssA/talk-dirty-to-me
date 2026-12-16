"""Write or verify icon-view records on a mounted installer. Emit JSON or exit 1."""

import argparse
import json
import os
import struct
import sys
from pathlib import Path

from ds_store import DSStore
from mac_alias import Alias

VOLUME = "Talk Dirty to Me"
BACKGROUND = ".background/Install.tiff"
POSITIONS = {f"{VOLUME}.app": (214, 245), "Applications": (554, 245)}
WINDOW = {
    "WindowBounds": "{{160, 130}, {768, 544}}",
    "ContainerShowSidebar": False,
    "ShowSidebar": False,
    "ShowPathbar": False,
    "ShowStatusBar": False,
    "ShowTabView": False,
    "ShowToolbar": False,
    "PreviewPaneVisibility": False,
    "SidebarWidth": 0,
}
ICONS = {
    "viewOptionsVersion": 1,
    "arrangeBy": "none",
    "backgroundType": 2,
    # Finder ignores the entire view, including its image, without the three colors.
    "backgroundColorRed": 1.0,
    "backgroundColorGreen": 1.0,
    "backgroundColorBlue": 1.0,
    "gridOffsetX": 0.0,
    "gridOffsetY": 0.0,
    "gridSpacing": 100.0,
    "iconSize": 112.0,
    "labelOnBottom": True,
    "scrollPositionX": 0.0,
    "scrollPositionY": 0.0,
    "showIconPreview": True,
    "showItemInfo": False,
    "textSize": 13.0,
}


def background_alias(volume: Path) -> bytes:
    image = volume / BACKGROUND
    if image.parent.is_symlink() or image.is_symlink() or not image.is_file():
        raise ValueError(f"Missing regular file {BACKGROUND}")
    alias = Alias.for_file(os.fsencode(image))
    if alias.volume is None or alias.volume.name != VOLUME.encode():
        raise ValueError(f"Expected a mounted disk image named {VOLUME}")
    # Keep the HFS+ file ID but never embed the builder's temporary mount path.
    alias.volume.posix_path = f"/Volumes/{VOLUME}"
    return alias.to_bytes()


def write(store: Path, alias: bytes) -> None:
    with DSStore.open(str(store), "w+") as records:
        records["."]["vSrn"] = ("long", 1)
        records["."]["icvl"] = ("type", b"icnv")
        records["."]["bwsp"] = WINDOW
        records["."]["icvp"] = {**ICONS, "backgroundImageAlias": alias}
        for name, point in POSITIONS.items():
            records[name]["Iloc"] = point


def verify(store: Path, alias: bytes) -> None:
    with DSStore.open(str(store), "r") as records:
        if (
            records["."]["vSrn"] != (b"long", 1)
            or records["."]["icvl"] != (b"type", b"icnv")
            or records["."]["bwsp"] != WINDOW
        ):
            raise ValueError("Unexpected Finder view or window bounds")
        icons = records["."]["icvp"]
        if not isinstance(icons, dict) or icons.pop("backgroundImageAlias") != alias:
            raise ValueError("The Finder background alias does not match Install.tiff")
        if icons != ICONS:
            raise ValueError("Unexpected Finder icon options")
        for name, point in POSITIONS.items():
            if records[name]["Iloc"] != point:
                raise ValueError(f"Unexpected Finder position for {name}")


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("action", choices=["write", "verify"])
    parser.add_argument("volume", type=Path)
    args = parser.parse_args()
    volume = args.volume.resolve()
    store = volume / ".DS_Store"
    try:
        if not volume.is_mount() or store.is_symlink():
            raise ValueError("Use the root of a mounted disk image")
        alias = background_alias(volume)
        if args.action == "write":
            write(store, alias)
        verify(store, alias)
    except (OSError, ValueError, KeyError, struct.error) as error:
        print(f"Rebuild the Finder layout. {error}", file=sys.stderr)
        return 1
    print(json.dumps({"background": BACKGROUND, "icons": POSITIONS}))
    return 0


if __name__ == "__main__":
    sys.exit(main())
