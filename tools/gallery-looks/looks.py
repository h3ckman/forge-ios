#!/usr/bin/env python3
# SPDX-License-Identifier: AGPL-3.0-only
"""Pictures of the Gallery as it really draws, in any look, and contact sheets of them.

The Gallery is built once (a plain `xcodebuild`, which this script prints and never runs),
installed into simulators of its own, and opened with its launch flags straight on an entry's
variant and state, or a scene at a step. The device's appearance, text size, Increase Contrast
and Reduce Transparency are set on the simulator, so iOS draws everything, bars and glass
included, as a person would see it. See README.md.

Commands:
  create [--helpers N] create the simulators that are missing, and N helper iPhones
  build                print the one xcodebuild command to run
  install              boot the simulators and install the built Gallery
  list                 write the registry (entries, variants, states) as JSON
  capture              pictures of some entries, in the looks you name
  area <group>         an area at the area matrix, then its contact sheets
  sheets <folder>      contact sheets of a capture folder
  reset                put the simulators' settings back to Light, Large, standard
  delete               delete every Looks simulator

Output goes to <temp>/gallery-looks/<area>/<commit>/, never into the repo.
"""
from __future__ import annotations

import argparse
import hashlib
import importlib.util
import json
import os
import plistlib
import re
import shlex
import shutil
import subprocess
import sys
import threading
import time
from concurrent.futures import ThreadPoolExecutor
from dataclasses import asdict, dataclass, replace
from pathlib import Path

sys.dont_write_bytecode = True  # no __pycache__ beside the tool, or beside sheets.py when it's imported

ROOT = Path(__file__).resolve().parents[2]
# The user's temp folder, the same inside and outside Claude Code's sandbox, so the build a plain
# `xcodebuild` writes is where this script looks.
TEMP = Path(subprocess.run(["getconf", "DARWIN_USER_TEMP_DIR"], capture_output=True, text=True).stdout.strip()
            or os.environ.get("TMPDIR", "/tmp"))
WORK = TEMP / "gallery-looks"
BUILD = WORK / "build"
APP = BUILD / "Build/Products/Debug-iphonesimulator/Gallery.app"

# The devices, named for this tool so other sessions' simulators are never touched, all in
# portrait: iPadOS doesn't let an app or `simctl` turn a resizable window, so landscape is only
# by hand in Simulator. Widths in points; both iPads are the regular size class, and the width
# gives our layout class (forge D-25: medium 600-839 pt, expanded 840-1199 pt).
DEVICES = {
    "iphone": {"name": "Looks iPhone 18 Pro Max", "width": 440, "class": "compact",
               "type": "com.apple.CoreSimulator.SimDeviceType.iPhone-18-Pro-Max"},
    "ipad-medium": {"name": "Looks iPad Pro 11", "width": 834, "class": "regular · medium",
                    "type": "com.apple.CoreSimulator.SimDeviceType.iPad-Pro-11-inch-M5-12GB"},
    "ipad-regular": {"name": "Looks iPad Pro 13", "width": 1032, "class": "regular · expanded",
                     "type": "com.apple.CoreSimulator.SimDeviceType.iPad-Pro-13-inch-M5-12GB"},
}
RUNTIME = "com.apple.CoreSimulator.SimRuntime.iOS-27-2"

# Dynamic Type, as the Gallery names it and as `simctl ui content_size` does.
TEXT_SIZES = {
    "xSmall": ("extra-small", "XS"), "small": ("small", "S"), "medium": ("medium", "M"), "large": ("large", "L"),
    "xLarge": ("extra-large", "XL"), "xxLarge": ("extra-extra-large", "XXL"),
    "xxxLarge": ("extra-extra-extra-large", "XXXL"),
    "accessibility1": ("accessibility-medium", "AX1"), "accessibility2": ("accessibility-large", "AX2"),
    "accessibility3": ("accessibility-extra-large", "AX3"), "accessibility4": ("accessibility-extra-extra-large", "AX4"),
    "accessibility5": ("accessibility-extra-extra-extra-large", "AX5"),
}
BACKDROPS = ["plain", "grouped", "photo", "darkPhoto", "busyTexture"]  # the five a glass check uses (rule 33)

# Tune's switches pinned to the device for every launch (UserDefaults' argument domain), so what
# a person set while looking live never leaks into a picture. The look's own values go on top.
PINNED_TUNE = {
    "appearance": "device", "theme": "thingforge", "textSize": "", "contrast": "device", "direction": "device",
    "language": "english", "stageWidth": "full", "motionSpeed": "1", "motionReduced": "false",
    "lengthUnit": "millimeters", "temperatureUnit": "celsius", "region": "device", "sampleDensity": "typical",
    "offline": "false", "colorVision": "none",
}

# Reduce Transparency has no `simctl ui` option. iOS keeps it in the Accessibility preferences
# domain, which `simctl spawn … defaults` writes; apps launched afterwards read it.
REDUCE_TRANSPARENCY_DOMAIN = "com.apple.Accessibility"
REDUCE_TRANSPARENCY_KEY = "EnhancedBackgroundContrastEnabled"


@dataclass(frozen=True)
class Look:
    """One picture: an entry (or scene) in one variant and state, on one device, in one look."""
    entry: str
    variant: str
    state: str
    device: str = "iphone"
    appearance: str = "light"
    text_size: str = "large"
    theme: str = "thingforge"
    contrast: bool = False
    reduce_transparency: bool = False
    rtl: bool = False
    backdrop: str | None = None
    try_it: bool = False
    scene_step: str | None = None
    is_scene: bool = False
    part: str = "looks"
    extra: str = ""  # more launch arguments, as "-key value -key value"

    @property
    def name(self) -> str:
        bits = [self.entry, self.variant, self.state, self.device, self.appearance, TEXT_SIZES[self.text_size][1].lower()]
        if self.theme != "thingforge":
            bits.append(self.theme)
        if self.contrast:
            bits.append("contrast")
        if self.reduce_transparency:
            bits.append("reduce-transparency")
        if self.rtl:
            bits.append("rtl")
        if self.backdrop:
            bits.append(self.backdrop)
        if self.try_it:
            bits.append("try-it")
        if self.scene_step:
            bits.append(self.scene_step)
        if self.extra:
            bits.append(re.sub(r"[^A-Za-z0-9.]+", "-", self.extra).strip("-"))
        return "--".join(bits)

    def label(self, commit: str) -> str:
        device = DEVICES[self.device]
        settings = [s for s, on in (("Increase Contrast", self.contrast), ("Reduce Transparency", self.reduce_transparency),
                                    ("Right to left", self.rtl)) if on]
        if self.backdrop:
            settings.append(f"backdrop {self.backdrop}")
        if self.try_it:
            settings.append("Try It")
        if self.scene_step:
            settings.append(f"step {self.scene_step}")
        if self.extra:
            settings.append(self.extra)
        lines = [
            f"{self.entry} · {self.variant} · {self.state}",
            f"{device['name'].removeprefix('Looks ')} · {device['class']} {device['width']} pt · "
            f"{self.appearance.title()} · {self.theme.title()} · {TEXT_SIZES[self.text_size][1]}",
            (" · ".join(settings) + " · " if settings else "") + f"at {short(commit)}",
        ]
        return "\n".join(lines)


def short(sha: str) -> str:
    """A commit as labels show it: nine characters, and "+dirty" for a build with uncommitted changes."""
    return sha[:9] + ("+dirty" if sha.endswith("+dirty") else "")


def run(*arguments: str, check: bool = True, quiet: bool = False) -> str:
    result = subprocess.run(arguments, capture_output=True, text=True)
    if check and result.returncode != 0:
        sys.exit(f"{' '.join(arguments)} failed ({result.returncode}):\n{result.stderr.strip()}")
    if not quiet and result.stderr.strip() and result.returncode != 0:
        print(result.stderr.strip(), file=sys.stderr)
    return result.stdout


def simctl(*arguments: str, check: bool = True, quiet: bool = False) -> str:
    return run("xcrun", "simctl", *arguments, check=check, quiet=quiet)


def commit() -> str:
    return run("git", "-C", str(ROOT), "rev-parse", "HEAD").strip()


APP_PATHS = ("Gallery", "Packages", "Forge.xcodeproj", "Config", "TestSupport")


def source_state() -> dict:
    """The last commit that changed what the Gallery is built from, and whether those sources have
    uncommitted changes. A commit that changes only this tool or the docs leaves it alone, so the
    pictures name a commit the Gallery really differs at."""
    dirty = run("git", "-C", str(ROOT), "status", "--porcelain", "--", *APP_PATHS)
    built = run("git", "-C", str(ROOT), "log", "-1", "--format=%H", "HEAD", "--", *APP_PATHS).strip()
    return {"commit": built or commit(), "dirty": bool(dirty.strip())}


def installs() -> dict[str, dict]:
    """What `install` recorded, by simulator UDID."""
    record = WORK / "installed.json"
    if not record.exists():
        sys.exit("No install recorded. Run `looks.py install` after building.")
    return json.loads(record.read_text())


def installed_commit(udid: str | None = None) -> str:
    """The commit the Gallery on `udid` (or the newest install) was built from, as `install`
    recorded it, so pictures name what they show; it says so when that build had uncommitted
    changes or the sources have moved since."""
    records = installs()
    if udid and udid not in records:
        sys.exit(f"No install recorded on {udid}. Run `looks.py install`.")
    installed = records[udid] if udid else max(records.values(), key=lambda r: r.get("at", 0))
    if installed["dirty"]:
        print(f"Note: the installed build had uncommitted changes on top of {installed['commit'][:9]}.", file=sys.stderr)
    if installed["commit"] != source_state()["commit"]:
        print(f"Note: the Gallery's sources are at {source_state()['commit'][:9]}, but the installed build is "
              f"{installed['commit'][:9]}; the pictures name the build's.", file=sys.stderr)
    return installed["commit"] + ("+dirty" if installed["dirty"] else "")


def bundle_id() -> str:
    info = APP / "Info.plist"
    if not info.exists():
        sys.exit(f"No Gallery build at {APP}. Run `looks.py build` and the command it prints first.")
    with info.open("rb") as file:
        return plistlib.load(file)["CFBundleIdentifier"]


def simulators() -> dict[str, str]:
    listing = json.loads(simctl("list", "devices", "--json"))
    return {device["name"]: device["udid"]
            for runtime in listing["devices"].values() for device in runtime if device.get("isAvailable", True)}


def devices() -> dict[str, str]:
    """Each of our device keys to its simulator's UDID."""
    by_name = simulators()
    missing = [d["name"] for d in DEVICES.values() if d["name"] not in by_name]
    if missing:
        sys.exit("Missing simulators: " + ", ".join(missing) + ". Run `looks.py create`.")
    return {key: by_name[d["name"]] for key, d in DEVICES.items()}


def helper_name(key: str, number: int) -> str:
    return f"{DEVICES[key]['name']} {number}"


def workers_all() -> dict[str, list[str]]:
    """Every Looks simulator by device key, reserved ones included."""
    by_name = simulators()
    found = devices()
    return {key: [found[key]] + [by_name[helper_name(key, n)] for n in range(2, 10) if helper_name(key, n) in by_name]
            for key in DEVICES}


def reserved() -> set[str]:
    """Simulators set aside (`reserve`), say while someone looks at one live: captures and installs
    leave them alone."""
    record = WORK / "reserved.json"
    return set(json.loads(record.read_text())) if record.exists() else set()


def workers() -> dict[str, list[str]]:
    """Each device key to its simulators: its own, then any helpers (`create --helpers N`), which
    are the same device type and share its looks to take them in parallel. Reserved ones are left out."""
    by_name = simulators()
    held = {by_name[name] for name in reserved() if name in by_name}
    pools = workers_all()
    return {key: [udid for udid in udids if udid not in held] for key, udids in pools.items()}


def boot(udid: str) -> None:
    simctl("boot", udid, check=False, quiet=True)  # fails harmlessly when it's already booted
    simctl("bootstatus", udid, "-b")


# MARK: - Device settings

_device_state: dict[tuple[str, str], str] = {}


def set_device(udid: str, appearance: str, text_size: str, contrast: bool, reduce_transparency: bool) -> None:
    """The device's own settings, changed only where they differ from what's set."""
    wanted = {
        "appearance": appearance,
        "content_size": TEXT_SIZES[text_size][0],
        "increase_contrast": "enabled" if contrast else "disabled",
    }
    for option, value in wanted.items():
        if _device_state.get((udid, option)) != value:
            simctl("ui", udid, option, value)
            _device_state[(udid, option)] = value
    transparency = "YES" if reduce_transparency else "NO"
    if _device_state.get((udid, "reduce_transparency")) != transparency:
        simctl("spawn", udid, "defaults", "write", REDUCE_TRANSPARENCY_DOMAIN, REDUCE_TRANSPARENCY_KEY, "-bool", transparency)
        read = simctl("spawn", udid, "defaults", "read", REDUCE_TRANSPARENCY_DOMAIN, REDUCE_TRANSPARENCY_KEY).strip()
        if read != ("1" if reduce_transparency else "0"):
            sys.exit(f"Reduce Transparency didn't take on {udid}: wrote {transparency}, read back {read!r}.")
        _device_state[(udid, "reduce_transparency")] = transparency


def launch_arguments(look: Look) -> list[str]:
    tune = dict(PINNED_TUNE, theme=look.theme, direction="rightToLeft" if look.rtl else "device")
    arguments = ["-GalleryHideTips", "-gallery.tryIt.style", "tryIt"]
    for key, value in tune.items():
        arguments += [f"-environment.{key}", value]
    if look.is_scene:
        arguments += ["-GalleryOpenScene", look.entry]
        if look.scene_step:
            arguments += ["-GallerySceneStep", look.scene_step]
    else:
        arguments += ["-GalleryOpenEntry", look.entry, "-GalleryVariant", look.variant, "-GalleryState", look.state]
        if look.backdrop:
            arguments += ["-GalleryBackdrop", look.backdrop]
        if look.try_it:
            arguments.append("-GalleryTryIt")
    return arguments + shlex.split(look.extra)


def capture(looks: list[Look], out: Path, settle: float) -> list[dict]:
    """Takes each look's picture into `out`: every simulator at once, each device's looks shared
    among its own simulator and its helpers."""
    pools = workers()
    bundle = bundle_id()
    out.mkdir(parents=True, exist_ok=True)
    wanted = {look.device for look in looks}
    empty = [DEVICES[key]["name"] for key in wanted if not pools[key]]
    if empty:
        sys.exit("Every simulator for " + ", ".join(empty) + " is reserved; `release` one first.")
    # Grouped so each device setting changes as rarely as possible, then cut into one run of
    # looks per simulator.
    def key(look: Look) -> tuple:
        return (look.reduce_transparency, look.contrast, look.appearance, look.text_size, look.entry)
    queues: list[tuple[str, list[Look]]] = []
    for device, udids in pools.items():
        mine = sorted((look for look in looks if look.device == device), key=key)
        size = -(-len(mine) // len(udids)) if mine else 0
        queues += [(udid, mine[i * size:(i + 1) * size]) for i, udid in enumerate(udids) if mine[i * size:(i + 1) * size]]
    for udid, _ in queues:
        boot(udid)
    done = []
    lock = threading.Lock()

    def take(udid: str, queue: list[Look]) -> None:
        sha = installed_commit(udid)
        for look in queue:
            set_device(udid, look.appearance, look.text_size, look.contrast, look.reduce_transparency)
            simctl("launch", "--terminate-running-process", udid, bundle, *launch_arguments(look))
            picture = out / f"{look.name}.png"
            settle_and_take(udid, picture, settle + (1.5 if look.try_it or look.is_scene else 0))
            quit = not is_running(udid, bundle)
            label = look.label(sha) + ("\nTHE GALLERY QUIT: the Home Screen, not the look" if quit else "")
            with lock:
                done.append({**asdict(look), "file": picture.name, "label": label, "commit": sha, "quit": quit})
                print(f"[{len(done)}/{len(looks)}] {picture.name}" + ("  <- the Gallery quit" if quit else ""), flush=True)
        simctl("terminate", udid, bundle, check=False)

    with ThreadPoolExecutor(max_workers=max(1, len(queues))) as pool:
        for future in [pool.submit(take, udid, queue) for udid, queue in queues]:
            future.result()
    shots = done
    manifest = out / "manifest.json"
    previous = json.loads(manifest.read_text())["looks"] if manifest.exists() else []
    kept = [shot for shot in previous if shot["file"] not in {s["file"] for s in shots}]
    commits = sorted({shot["commit"] for shot in kept + shots})
    manifest.write_text(json.dumps({"commit": " and ".join(commits), "looks": kept + shots}, indent=2))
    return shots


def is_running(udid: str, bundle: str) -> bool:
    """Whether the Gallery is still running after its picture: a launch that crashed shows the
    Home Screen, which is no picture of the look."""
    return f"UIKitApplication:{bundle}[" in simctl("spawn", udid, "launchctl", "list", check=False)


def is_blank(picture: Path) -> bool:
    """Whether everything between the status bar and the home indicator is one flat color: a launch
    frame, not the Gallery."""
    spread = run("magick", str(picture), "-crop", "+0+300", "+repage", "-gravity", "south", "-chop", "0x150",
                 "-format", "%[fx:standard_deviation]", "info:")
    return float(spread.strip() or 0) < 0.0005


def settle_and_take(udid: str, picture: Path, settle: float, tries: int = 4, blank_tries: int = 8) -> None:
    """Waits `settle` seconds, then takes pictures until two in a row match, so a first launch
    or a presentation still arriving is never caught halfway. A blank frame never counts as
    settled; after `blank_tries` it's kept and `blanks` lists it. An entry that never stops moving
    keeps the last picture, after `tries`."""
    time.sleep(settle)
    previous = None
    taken = 0
    while taken < tries + blank_tries:
        simctl("io", udid, "screenshot", "--type=png", str(picture))
        taken += 1
        blank = is_blank(picture)
        current = hashlib.sha256(picture.read_bytes()).digest()
        if current == previous and not blank:
            return
        if not blank and taken >= tries:
            return
        previous = current
        time.sleep(1.0 if blank else 0.5)


# MARK: - The registry

def registry(refresh: bool = False) -> dict:
    """The registry as the installed Gallery lists it (`-GalleryListEntries`), cached per installed
    build. The app's data folder outlives a reinstall, so the old listing is removed before asking."""
    bundle = bundle_id()
    free = workers()["iphone"]
    if not free:
        sys.exit("Every iPhone is reserved; `release` one to read the registry.")
    udid = free[0]
    cache = WORK / f"registry-{installed_commit(udid).replace('+', '-')}.json"
    if cache.exists() and not refresh:
        return json.loads(cache.read_text())
    boot(udid)
    container = Path(simctl("get_app_container", udid, bundle, "data").strip())
    listing = container / "Documents/registry.json"
    listing.unlink(missing_ok=True)
    simctl("launch", "--terminate-running-process", udid, bundle, "-GalleryListEntries", "registry.json")
    for _ in range(40):
        if listing.exists():
            break
        time.sleep(0.25)
    else:
        sys.exit(f"The Gallery wrote no listing at {listing}.")
    time.sleep(0.5)
    data = json.loads(listing.read_text())
    WORK.mkdir(parents=True, exist_ok=True)
    cache.write_text(json.dumps(data, indent=2))
    (WORK / "registry.json").write_text(json.dumps(data, indent=2))  # the newest, for scripts that read it
    return data


def select(data: dict, group: str | None, ids: list[str] | None) -> list[dict]:
    entries = data["entries"]
    if ids:
        by_id = {entry["id"]: entry for entry in entries}
        unknown = [i for i in ids if i not in by_id]
        if unknown:
            sys.exit("Unknown entries: " + ", ".join(unknown))
        return [by_id[i] for i in ids]
    groups = sorted({entry["group"] for entry in entries})
    if group not in groups:
        sys.exit(f"Unknown group {group!r}; the groups are {', '.join(groups)}.")
    return [entry for entry in entries if entry["group"] == group]


def on(entry: dict, device: str, variant: dict | None = None) -> bool:
    """Whether the entry (and variant) is for that device."""
    platform = "iPhone" if device == "iphone" else "iPad"
    return platform in entry["platforms"] and (variant is None or platform in variant["platforms"])


def phone_or_pad(entry: dict, variant: dict) -> str:
    """The device a variant is drawn on when the look asks for iPhone: its own platform's."""
    return "iphone" if on(entry, "iphone", variant) else "ipad-medium"


# MARK: - The area matrix

GLASS_PARTS = {(False, True): "4-glass-reduce-transparency", (True, False): "5-glass-increase-contrast",
               (True, True): "6-glass-both"}

def area_looks(entries: list[dict], rtl_entries: list[str] | None, transparency_check: bool,
               theme: str, try_it: bool, ipad_both: bool = False, ipad_variants: bool = False) -> list[Look]:
    """The area matrix (README.md): the default look on each device, two big text sizes, every
    other variant and state, the glass checks and a right-to-left spot check. `ipad_both` draws
    each iPad in Light and Dark; `ipad_variants` draws every other variant and state on both iPads
    too, for entries that branch at the regular width."""
    ipads = (("ipad-medium", "light"), ("ipad-medium", "dark"), ("ipad-regular", "light"), ("ipad-regular", "dark")) \
        if ipad_both else (("ipad-medium", "dark"), ("ipad-regular", "light"))
    looks: list[Look] = []
    for entry in entries:
        is_scene = entry["layer"] == "scene"
        default_variant = entry["variants"][0]
        base = Look(entry=entry["id"], variant=default_variant["id"], state=entry["states"][0], theme=theme,
                    try_it=try_it and entry["stage"] == "screen" and not is_scene, is_scene=is_scene)
        for device, appearance in (("iphone", "light"), ("iphone", "dark"), *ipads):
            if on(entry, device, default_variant):
                looks.append(replace(base, device=device, appearance=appearance, part="1-default"))
        phone = phone_or_pad(entry, default_variant)
        for size in ("xxxLarge", "accessibility5"):
            looks.append(replace(base, device=phone, appearance="dark", text_size=size, part="2-text-size"))
        if not is_scene:
            for variant in entry["variants"]:
                for state in variant_states(entry, variant):
                    if (variant["id"], state) == (default_variant["id"], entry["states"][0]):
                        continue
                    looks.append(replace(base, variant=variant["id"], state=state, device=phone_or_pad(entry, variant),
                                         part="3-variants-and-states"))
                    if ipad_variants and entry["branchesAtRegularWidth"]:
                        for device in ("ipad-medium", "ipad-regular"):
                            if on(entry, device, variant):
                                looks.append(replace(base, variant=variant["id"], state=state, device=device,
                                                     part="3-variants-and-states-ipad"))
        if transparency_check and not is_scene:
            # A whole-screen entry running live has no stage, so the backdrop can't reach it: once per setting.
            backdrops = [None] if base.try_it else BACKDROPS
            for contrast, transparency in ((False, True), (True, False), (True, True)):
                for appearance in ("light", "dark"):
                    for backdrop in backdrops:
                        looks.append(replace(base, device=phone, appearance=appearance, contrast=contrast,
                                             reduce_transparency=transparency, backdrop=backdrop,
                                             part=GLASS_PARTS[(contrast, transparency)]))
    spot = rtl_entries if rtl_entries is not None else [entry["id"] for entry in entries[:3]]
    for entry in entries:
        if entry["id"] in spot:
            variant = entry["variants"][0]
            looks.append(Look(entry=entry["id"], variant=variant["id"], state=entry["states"][0], theme=theme,
                              device=phone_or_pad(entry, variant), rtl=True, is_scene=entry["layer"] == "scene",
                              try_it=try_it and entry["stage"] == "screen" and entry["layer"] != "scene",
                              part="7-right-to-left"))
    return looks


# MARK: - Contact sheets

def contact_sheets_module():
    """`tools/contact-sheets/sheets.py`, for its frame and sheet layout."""
    spec = importlib.util.spec_from_file_location("contact_sheets", ROOT / "tools/contact-sheets/sheets.py")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def frame_order(shot: dict) -> tuple:
    """A row's frames in one order whatever order the simulators finished in: device, appearance,
    text size, settings, backdrop, then variant and state."""
    sizes = list(TEXT_SIZES)
    backdrops = BACKDROPS + ["cameraFeed", "plate"]
    return (list(DEVICES).index(shot["device"]), shot["appearance"] != "light", sizes.index(shot["text_size"]),
            shot["contrast"], shot["reduce_transparency"], shot["rtl"],
            backdrops.index(shot["backdrop"]) if shot["backdrop"] in backdrops else -1, shot["variant"], shot["state"])


def sheets(folder: Path, width: int, quality: int) -> list[Path]:
    """One sheet per part of the matrix, one row per entry, each frame labeled."""
    manifest = json.loads((folder / "manifest.json").read_text())
    layout = contact_sheets_module()
    frames_dir = folder / "frames"
    frames_dir.mkdir(exist_ok=True)
    parts: dict[str, dict[str, list[dict]]] = {}
    for shot in manifest["looks"]:
        parts.setdefault(shot["part"], {}).setdefault(shot["entry"], []).append(shot)
    made = []
    for part, rows in sorted(parts.items()):
        rows_of_frames = []
        for entry, shots in rows.items():
            frames = []
            for shot in sorted(shots, key=frame_order):
                picture = folder / shot["file"]
                # sheets.py gives a frame twice the width when its file name says iPad.
                frames.append(layout.frame(picture, shot["label"], frames_dir / shot["file"], width))
            rows_of_frames.append(frames)
        out = folder / f"sheet-{part}.jpg"
        commits = sorted({short(shot["commit"]) for shot_list in rows.values() for shot in shot_list})
        layout.sheet(rows_of_frames, f"{folder.parent.name} · {part.split('-', 1)[-1].replace('-', ' ')} · "
                                     f"{' and '.join(commits)}", out, quality)
        made.append(out)
        print(out)
    return made


# MARK: - Commands

def command_build(_: argparse.Namespace) -> None:
    print("Run this as a plain command (outside the sandbox, in the background), then `looks.py install`:")
    print(f"xcodebuild -project {ROOT}/Forge.xcodeproj -scheme Gallery -destination 'generic/platform=iOS Simulator' "
          f"-derivedDataPath {BUILD} -quiet build")


def command_create(arguments: argparse.Namespace) -> None:
    existing = simulators()
    names = [(d["name"], d["type"]) for d in DEVICES.values()]
    names += [(helper_name("iphone", n), DEVICES["iphone"]["type"]) for n in range(2, arguments.helpers + 2)]
    for name, device_type in names:
        if name not in existing:
            print(f"{name}: {simctl('create', name, device_type, RUNTIME).strip()}")


def command_delete(_: argparse.Namespace) -> None:
    for name, udid in simulators().items():
        if name.startswith("Looks "):
            simctl("delete", udid)
            print(f"Deleted {name}")


def command_install(arguments: argparse.Namespace) -> None:
    pools = workers()
    names = {udid: name for name, udid in simulators().items()}
    app = Path(arguments.app) if arguments.app else APP
    if arguments.app and not arguments.commit:
        sys.exit("--app needs --commit: the commit that app was built from, for its pictures' labels.")
    state = {"commit": arguments.commit, "dirty": False} if arguments.commit else source_state()
    state["at"] = time.time()
    record = WORK / "installed.json"
    records = json.loads(record.read_text()) if record.exists() else {}
    if "commit" in records:  # the older, single record: it held for every simulator
        records = {udid: records for pool in workers_all().values() for udid in pool}
    only = set(arguments.only or [])
    by_name = simulators()
    if only - set(by_name):
        sys.exit("No simulator named " + ", ".join(sorted(only - set(by_name))))
    for key in arguments.devices or list(DEVICES):
        for udid in pools[key]:
            if only and udid not in {by_name[name] for name in only}:
                continue
            boot(udid)
            simctl("install", udid, str(app))
            # Assumes the build was made from the sources as they are now, as `build` says to.
            records[udid] = state
            print(f"Installed {app.name} on {names.get(udid, udid)} at {state['commit'][:9]}"
                  + (" with uncommitted changes" if state["dirty"] else ""))
    record.write_text(json.dumps(records, indent=2))


def command_reserve(arguments: argparse.Namespace) -> None:
    held = reserved() | set(arguments.names)
    unknown = held - set(simulators())
    if unknown:
        sys.exit("No simulator named " + ", ".join(sorted(unknown)))
    WORK.mkdir(parents=True, exist_ok=True)
    (WORK / "reserved.json").write_text(json.dumps(sorted(held)))
    print("Reserved: " + ", ".join(sorted(held)))


def command_release(arguments: argparse.Namespace) -> None:
    held = set() if arguments.all else reserved() - set(arguments.names)
    (WORK / "reserved.json").write_text(json.dumps(sorted(held)))
    print("Reserved: " + (", ".join(sorted(held)) or "none"))


def command_list(arguments: argparse.Namespace) -> None:
    data = registry(refresh=True)
    entries = data["entries"] if not arguments.group else select(data, arguments.group, None)
    if arguments.json:
        print(json.dumps(entries, indent=2))
        return
    for entry in entries:
        variants = ",".join(v["id"] for v in entry["variants"])
        print(f"{entry['group']:22} {entry['id']:44} {entry['stage']:7} {'/'.join(entry['platforms']):12} "
              f"variants={variants} states={','.join(entry['states'])}")


def out_folder(area: str, sha: str) -> Path:
    return WORK / area / (sha[:12] + ("-dirty" if sha.endswith("+dirty") else ""))


def variant_states(entry: dict, variant: dict) -> list[str]:
    """The states a variant shows: its own list where the registry gives one, else the entry's."""
    return variant.get("states") or entry["states"]

def command_capture(arguments: argparse.Namespace) -> None:
    data = registry()
    entries = select(data, arguments.group, arguments.entries)
    looks = []
    for entry in entries:
        is_scene = entry["layer"] == "scene"
        variants = entry["variants"] if arguments.all_variants else [
            next((v for v in entry["variants"] if v["id"] == arguments.variant), entry["variants"][0])]
        for variant in variants:
            shown = variant_states(entry, variant)
            states = shown if arguments.all_states else [arguments.state if arguments.state in shown else shown[0]]
            for state in states:
                for device in arguments.device:
                    if not on(entry, device, variant):
                        continue
                    for appearance in arguments.appearance:
                        for size in arguments.text_size:
                            for backdrop in arguments.backdrop or [None]:
                                looks.append(Look(
                                    entry=entry["id"], variant=variant["id"], state=state, device=device,
                                    appearance=appearance, text_size=size, theme=arguments.theme,
                                    contrast=arguments.contrast, reduce_transparency=arguments.reduce_transparency,
                                    rtl=arguments.rtl, backdrop=backdrop, is_scene=is_scene,
                                    try_it=arguments.try_it and entry["stage"] == "screen" and not is_scene,
                                    scene_step=arguments.step, part=arguments.part,
                                    extra=" ".join(arguments.launch_arg or [])))
    area = arguments.name or arguments.group or "entries"
    out = out_folder(area, installed_commit())
    capture(looks, out, arguments.settle)
    if arguments.sheets:
        sheets(out, arguments.width, arguments.quality)
    print(out)


def command_area(arguments: argparse.Namespace) -> None:
    data = registry()
    groups = arguments.group or []
    entries = [entry for group in groups for entry in select(data, group, None)] if groups else select(data, None, arguments.entries)
    transparency = arguments.glass_checks if arguments.glass_checks is not None else "glassAndOverlays" in groups
    looks = area_looks(entries, arguments.rtl, transparency, arguments.theme, not arguments.no_try_it,
                       arguments.ipad_both, arguments.ipad_variants)
    if arguments.devices:
        looks = [look for look in looks if look.device in arguments.devices]
    print(f"{len(looks)} looks of {len(entries)} entries")
    if arguments.dry_run:
        for look in looks:
            print(look.part, look.name)
        return
    out = out_folder(arguments.name or "+".join(groups) or "entries", installed_commit())
    capture(looks, out, arguments.settle)
    sheets(out, arguments.width, arguments.quality)
    print(out)


def command_merge(arguments: argparse.Namespace) -> None:
    """Moves one capture folder's looks into another, replacing any of the same name, and lays the
    sheets out again: for a re-take taken apart (say, on another build while the main run went on)."""
    source, target = Path(arguments.source), Path(arguments.target)
    incoming = json.loads((source / "manifest.json").read_text())["looks"]
    manifest = target / "manifest.json"
    existing = json.loads(manifest.read_text())["looks"] if manifest.exists() else []
    names = {shot["file"] for shot in incoming}
    for shot in incoming:
        shutil.copy2(source / shot["file"], target / shot["file"])
    looks = [shot for shot in existing if shot["file"] not in names] + incoming
    commits = sorted({shot["commit"] for shot in looks})
    manifest.write_text(json.dumps({"commit": " and ".join(commits), "looks": looks}, indent=2))
    print(f"Merged {len(incoming)} looks into {target}")
    sheets(target, arguments.width, arguments.quality)


def command_sheets(arguments: argparse.Namespace) -> None:
    sheets(Path(arguments.folder), arguments.width, arguments.quality)


def blank_files(folder: Path) -> list[str]:
    return [picture.name for picture in sorted(folder.glob("*.png")) if is_blank(picture)]


def command_blanks(arguments: argparse.Namespace) -> None:
    folder = Path(arguments.folder)
    for name in blank_files(folder):
        print(name)
    for shot in json.loads((folder / "manifest.json").read_text())["looks"]:
        if shot.get("quit"):
            print(f"{shot['file']}  (the Gallery quit)")


def command_retake(arguments: argparse.Namespace) -> None:
    """Takes some of a folder's looks again, on the installed build, and lays its sheets out again;
    each frame keeps the commit it was taken at."""
    folder = Path(arguments.folder)
    manifest = json.loads((folder / "manifest.json").read_text())
    wanted = set(arguments.files) | (set(blank_files(folder)) if arguments.blanks else set())
    fields = set(Look.__dataclass_fields__)
    looks = [Look(**{k: v for k, v in shot.items() if k in fields}) for shot in manifest["looks"] if shot["file"] in wanted]
    missing = wanted - {shot["file"] for shot in manifest["looks"]}
    if missing:
        sys.exit("Not in the manifest: " + ", ".join(sorted(missing)))
    print(f"Retaking {len(looks)} looks")
    capture(looks, folder, arguments.settle)
    sheets(folder, arguments.width, arguments.quality)


def command_reset(_: argparse.Namespace) -> None:
    for udid in [udid for pool in workers().values() for udid in pool]:
        boot(udid)
        set_device(udid, "light", "large", False, False)
    print("Light · Large · standard contrast · Reduce Transparency off, on every Looks simulator not reserved")


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    commands = parser.add_subparsers(dest="command", required=True)
    commands.add_parser("build", help="print the build command").set_defaults(run=command_build)

    create = commands.add_parser("create", help="create the simulators that are missing")
    create.add_argument("--helpers", type=int, default=0, help="extra iPhones that share the iPhone's looks")
    create.set_defaults(run=command_create)
    commands.add_parser("delete", help="delete every Looks simulator").set_defaults(run=command_delete)

    install = commands.add_parser("install", help="install the built Gallery on the simulators")
    install.add_argument("--devices", nargs="+", choices=list(DEVICES))
    install.add_argument("--only", nargs="+", metavar="NAME", help="install only on these simulators, by name")
    install.add_argument("--app", help="a Gallery.app built elsewhere (a scratch build), instead of this tool's build")
    install.add_argument("--commit", help="with --app: the commit it was built from")
    install.set_defaults(run=command_install)

    listing = commands.add_parser("list", help="list the registry")
    listing.add_argument("--group")
    listing.add_argument("--json", action="store_true")
    listing.set_defaults(run=command_list)

    def output_options(sub: argparse.ArgumentParser) -> None:
        sub.add_argument("--settle", type=float, default=2.0, help="seconds to wait after launch (default 2)")
        sub.add_argument("--width", type=int, default=260, help="a frame's width on a sheet, in px (iPad twice)")
        sub.add_argument("--quality", type=int, default=80, help="JPEG quality of the sheets")
        sub.add_argument("--theme", choices=["thingforge", "system"], default="thingforge")

    take = commands.add_parser("capture", help="pictures of some entries in the looks you name")
    which = take.add_mutually_exclusive_group(required=True)
    which.add_argument("--group", help="a registry group, such as glassAndOverlays")
    which.add_argument("--entries", nargs="+", help="entry or scene ids")
    take.add_argument("--variant", help="a variant id (default: each entry's default)")
    take.add_argument("--state", help="a state (default: each entry's default)")
    take.add_argument("--all-variants", action="store_true")
    take.add_argument("--all-states", action="store_true")
    take.add_argument("--device", nargs="+", choices=list(DEVICES), default=["iphone"])
    take.add_argument("--appearance", nargs="+", choices=["light", "dark"], default=["light"])
    take.add_argument("--text-size", nargs="+", choices=list(TEXT_SIZES), default=["large"])
    take.add_argument("--backdrop", nargs="+", choices=BACKDROPS + ["cameraFeed", "plate"])
    take.add_argument("--contrast", action="store_true", help="Increase Contrast on")
    take.add_argument("--reduce-transparency", action="store_true")
    take.add_argument("--rtl", action="store_true", help="the Gallery's right-to-left switch")
    take.add_argument("--try-it", action="store_true", help="run whole-screen entries live, as Try It does")
    take.add_argument("--step", help="a scene's step (-GallerySceneStep)")
    take.add_argument("--launch-arg", action="append", metavar="'-KEY VALUE'",
                      help="more launch arguments for each look, such as a scratch build's '-scratch.holdFill 0.5'; repeatable")
    take.add_argument("--name", help="the output folder's name (default: the group, or 'entries')")
    take.add_argument("--part", default="looks", help="the sheet these pictures go on")
    take.add_argument("--sheets", action="store_true", help="lay out the folder's sheets afterwards")
    output_options(take)
    take.set_defaults(run=command_capture)

    area = commands.add_parser("area", help="an area at the area matrix, with its sheets")
    area.add_argument("group", nargs="*", help="one or more registry groups, such as glassAndOverlays")
    area.add_argument("--entries", nargs="+", help="entry ids instead of a group")
    area.add_argument("--rtl", nargs="*", help="the right-to-left spot check's entries (default: the first three)")
    area.add_argument("--glass-checks", action=argparse.BooleanOptionalAction, default=None,
                      help="Reduce Transparency and Increase Contrast over the five backdrops (default: on for glassAndOverlays)")
    area.add_argument("--no-try-it", action="store_true", help="show whole-screen entries' stage pictures, not Try It")
    area.add_argument("--ipad-both", action="store_true", help="each iPad in Light and Dark, not one each")
    area.add_argument("--ipad-variants", action="store_true",
                      help="every other variant and state on both iPads too, for entries that branch at the regular width")
    area.add_argument("--devices", nargs="+", choices=list(DEVICES), help="take only these devices' looks")
    area.add_argument("--name", help="the output folder's name, to add groups to an area already taken (default: the groups)")
    area.add_argument("--dry-run", action="store_true", help="list the looks without taking them")
    output_options(area)
    area.set_defaults(run=command_area)

    blanks = commands.add_parser("blanks", help="list a capture folder's blank frames")
    blanks.add_argument("folder")
    blanks.set_defaults(run=command_blanks)

    retake = commands.add_parser("retake", help="take some of a folder's looks again, then its sheets")
    retake.add_argument("folder")
    retake.add_argument("files", nargs="*", help="picture file names from the folder's manifest")
    retake.add_argument("--blanks", action="store_true", help="every blank frame in the folder too")
    output_options(retake)
    retake.set_defaults(run=command_retake)

    merge = commands.add_parser("merge", help="move one capture folder's looks into another, then its sheets")
    merge.add_argument("source")
    merge.add_argument("target")
    merge.add_argument("--width", type=int, default=260)
    merge.add_argument("--quality", type=int, default=80)
    merge.set_defaults(run=command_merge)

    sheet = commands.add_parser("sheets", help="contact sheets of a capture folder")
    sheet.add_argument("folder")
    sheet.add_argument("--width", type=int, default=260)
    sheet.add_argument("--quality", type=int, default=80)
    sheet.set_defaults(run=command_sheets)

    commands.add_parser("reset", help="put the simulators back to Light, Large, standard").set_defaults(run=command_reset)

    reserve = commands.add_parser("reserve", help="set simulators aside, by name, for someone looking live")
    reserve.add_argument("names", nargs="+")
    reserve.set_defaults(run=command_reserve)
    release = commands.add_parser("release", help="give reserved simulators back to captures")
    release.add_argument("names", nargs="*")
    release.add_argument("--all", action="store_true")
    release.set_defaults(run=command_release)

    arguments = parser.parse_args()
    if getattr(arguments, "command", None) == "area" and not (arguments.group or arguments.entries):
        parser.error("area needs a group or --entries")
    arguments.run(arguments)
    return 0


if __name__ == "__main__":
    sys.exit(main())
