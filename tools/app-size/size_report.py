#!/usr/bin/env python3
# SPDX-License-Identifier: AGPL-3.0-only
"""App Store size report for Forge: per-variant download and install sizes, by component.

Reads an archived Forge.app (a Release archive for generic iOS) and works out what App
Thinning sends to each device variant, without signing (CI has no team, and Apple's own
export needs one):

- Architectures: the archive is arm64-only, iOS's only device architecture, so nothing to
  remove. A Mach-O with any other slice is an error: it means a Simulator or Mac slice leaked.
- Asset catalogs: each `.car` is thinned per variant with `assetutil`, as App Thinning does.
- Install size: the thinned bundle's bytes. Download size: the bundle zipped (deflate per
  file, like Apple's thinning report's "compressed"). The App Store also encrypts executable
  code (FairPlay), which then doesn't compress, so the report also gives a worst case that
  counts every Mach-O `__TEXT` segment uncompressed. The budget is checked on the worst case.

The main binary links the Swift packages statically; a linker map (`LD_GENERATE_MAP_FILE=YES`)
splits it by package. Without one, the main binary is one row.

  size_report.py --app Forge.app [--link-map Forge-LinkMap-normal-arm64.txt]
                 [--baseline main.json] [--json out.json] [--markdown out.md]

Exit status: 0 within the limit (warnings past the budget or on big growth are printed as
GitHub annotations), 1 past Apple's cellular download limit, 2 on a broken bundle.
"""
import argparse
import fnmatch
import json
import os
import re
import struct
import subprocess
import sys
import tempfile
import zlib

HERE = os.path.dirname(os.path.abspath(__file__))
MB = 1_000_000  # App Store Connect and the cellular limit count in decimal megabytes.

MH_MAGIC_64 = 0xFEEDFACF
FAT_MAGICS = {0xCAFEBABE, 0xCAFEBABF}
LC_SEGMENT_64 = 0x19
LC_BUILD_VERSION = 0x32
CPU_TYPE_ARM64 = 0x0100000C
PLATFORM_IOS = 2
MODEL_SUFFIXES = (".gguf", ".safetensors")


def deflated(data):
    c = zlib.compressobj(6, zlib.DEFLATED, -15)
    return len(c.compress(data)) + len(c.flush())


def zip_overhead(name):
    # Local header + central directory entry, both carrying the name.
    return 30 + 46 + 2 * len(name.encode())


def macho_text(data):
    """(text_offset, text_size) of a thin arm64 iOS-device Mach-O, None if not Mach-O. Raises on
    what should never reach the bundle: fat or non-arm64 binaries, Simulator or Mac slices, and
    debug info (a __DWARF segment)."""
    if len(data) < 32:
        return None
    magic_be = struct.unpack(">I", data[:4])[0]
    if magic_be in FAT_MAGICS:
        raise ValueError("fat (multi-architecture) Mach-O")
    magic, cputype, _, _, ncmds, _, _, _ = struct.unpack("<IiiIIIII", data[:32])
    if magic != MH_MAGIC_64:
        return None
    if cputype != CPU_TYPE_ARM64:
        raise ValueError(f"non-arm64 Mach-O (cputype {cputype:#x})")
    off = 32
    text = (0, 0)
    for _ in range(ncmds):
        cmd, size = struct.unpack("<II", data[off:off + 8])
        if cmd == LC_SEGMENT_64:
            segname = data[off + 8:off + 24].rstrip(b"\0").decode()
            fileoff, filesize = struct.unpack("<QQ", data[off + 40:off + 56])
            if segname == "__TEXT":
                text = (fileoff, filesize)
            elif segname == "__DWARF":
                raise ValueError("carries debug info (__DWARF segment)")
        elif cmd == LC_BUILD_VERSION:
            platform = struct.unpack("<I", data[off + 8:off + 12])[0]
            if platform != PLATFORM_IOS:
                raise ValueError(f"not an iOS device slice (platform {platform}; 7 is the Simulator, 1 macOS)")
        off += size
    return text


def thin_car(path, args, tmp):
    out = os.path.join(tmp, "thin.car")
    if os.path.exists(out):
        os.remove(out)
    r = subprocess.run(["xcrun", "assetutil", *args, "-o", out, path], capture_output=True, text=True)
    if r.returncode != 0 or not os.path.exists(out):
        raise RuntimeError(f"assetutil failed on {path}: {r.stderr.strip()}")
    with open(out, "rb") as f:
        return f.read()


def measure(data, name):
    """install, download (zip), download worst case (encrypted code uncompressed)."""
    install = len(data)
    download = deflated(data) + zip_overhead(name)
    worst = download
    text = macho_text(data)
    if text and text[1]:
        start, size = text
        worst = deflated(data[:start] + data[start + size:]) + size + zip_overhead(name)
    return install, download, worst


def component_for(rel, components):
    for comp in components:
        if any(fnmatch.fnmatch(rel, pat) for pat in comp["files"]):
            return comp["name"]
    return None


def object_module(path):
    """The module an object file in the linker map belongs to: the app target's objects sit
    in Forge.build/…/Objects-normal/, each SwiftPM target is one <Module>.o."""
    if "/Forge.build/" in path and "/Objects-normal/" in path:
        return "Forge"
    m = re.search(r"/([^/()]+)\.o\)?$", path)
    return m.group(1) if m else ""


def link_map_split(path, binary_components):
    """Symbol bytes per binary component, from an ld64/ld-prime linker map."""
    files = {}
    totals = {}
    section = None
    rx_file = re.compile(r"^\[\s*(\d+)\]\s+(.*)$")
    rx_sym = re.compile(r"^0x[0-9A-Fa-f]+\s+0x([0-9A-Fa-f]+)\s+\[\s*(\d+)\]")
    with open(path, errors="replace") as f:
        for line in f:
            if line.startswith("# Object files:"):
                section = "files"
                continue
            if line.startswith("# Sections:"):
                section = "sections"
                continue
            if line.startswith("# Symbols:"):
                section = "symbols"
                continue
            if line.startswith("# Dead Stripped Symbols:"):
                break
            if section == "files":
                m = rx_file.match(line)
                if m:
                    files[int(m.group(1))] = m.group(2)
            elif section == "symbols":
                m = rx_sym.match(line)
                if m:
                    module = object_module(files.get(int(m.group(2)), ""))
                    name = "App binary: Swift runtime glue, stubs, other"
                    for comp in binary_components:
                        if module in comp["modules"]:
                            name = comp["name"]
                            break
                    totals[name] = totals.get(name, 0) + int(m.group(1), 16)
    return totals


def build_report(app, link_map, config):
    exe = None
    with open(os.path.join(app, "Info.plist"), "rb") as f:
        import plistlib
        exe = plistlib.load(f).get("CFBundleExecutable")
    variants = config["variants"]
    rows = {}  # component -> {"install": [per variant], "download": [...], "worst": [...]}
    problems = []

    def add(comp, i, vals):
        r = rows.setdefault(comp, {"install": [0] * len(variants), "download": [0] * len(variants), "worst": [0] * len(variants)})
        r["install"][i] += vals[0]
        r["download"][i] += vals[1]
        r["worst"][i] += vals[2]

    main_binary = None
    with tempfile.TemporaryDirectory() as tmp:
        for root, _, names in os.walk(app):
            for n in sorted(names):
                path = os.path.join(root, n)
                if os.path.islink(path):
                    continue
                rel = os.path.relpath(path, app)
                if ".dSYM/" in rel:
                    problems.append(f"{rel}: a dSYM inside the app")
                    continue
                if rel.endswith(MODEL_SUFFIXES):
                    problems.append(f"{rel}: model weights belong in the Background Assets download, never the bundle (docs/features/ai.md)")
                    continue
                with open(path, "rb") as f:
                    data = f.read()
                try:
                    if rel.endswith(".car"):
                        per_variant = [measure(thin_car(path, v["assetutil"], tmp), rel) for v in variants]
                    else:
                        per_variant = [measure(data, rel)] * len(variants)
                except ValueError as e:
                    problems.append(f"{rel}: {e}")
                    continue
                if rel == exe:
                    main_binary = per_variant[0]
                    continue
                comp = component_for(rel, config["components"]) or "Other files (Info.plist, signatures, strings)"
                for i, vals in enumerate(per_variant):
                    add(comp, i, vals)

    if main_binary is None:
        problems.append(f"main executable {exe!r} not found")
    else:
        split = link_map_split(link_map, config["binary_components"]) if link_map else {}
        total = sum(split.values())
        if not total:
            split, total = {"App binary": 1}, 1
        for comp, share in sorted(split.items(), key=lambda kv: -kv[1]):
            vals = tuple(round(v * share / total) for v in main_binary)
            for i in range(len(variants)):
                add(comp, i, vals)

    totals = {k: [sum(r[k][i] for r in rows.values()) for i in range(len(variants))] for k in ("install", "download", "worst")}
    return {
        "variants": [v["name"] for v in variants],
        "components": rows,
        "totals": totals,
        "main_binary_split_by_link_map": bool(link_map),
        "problems": problems,
    }


def mb(n):
    return f"{n / MB:.1f} MB"


def delta(n, base):
    if base is None:
        return ""
    d = n - base
    if abs(d) < 50_000:
        return " (±0)"
    return f" ({'+' if d > 0 else '−'}{abs(d) / MB:.1f})"


def markdown(report, base, config, verdict):
    v = report["variants"]
    bt = base["totals"] if base else None
    out = ["## App size", ""]
    out.append(f"{verdict}")
    out.append("")
    out.append("| Variant | Download | Download, worst case | Install |")
    out.append("|---|---:|---:|---:|")
    for i, name in enumerate(v):
        bi = base["variants"].index(name) if base and name in base["variants"] else None
        g = lambda k: delta(report["totals"][k][i], bt[k][bi] if bi is not None else None)
        out.append(f"| {name} | {mb(report['totals']['download'][i])}{g('download')} | {mb(report['totals']['worst'][i])}{g('worst')} | {mb(report['totals']['install'][i])}{g('install')} |")
    out.append("")
    out.append(f"Budget {config['budget_mb']} MB, Apple's cellular limit {config['limit_mb']} MB, both on the worst case. Changes in brackets are against `main`.")
    out.append("")
    out.append(f"<details><summary>By component ({v[0]})</summary>")
    out.append("")
    out.append("| Component | Download | Worst case | Install |")
    out.append("|---|---:|---:|---:|")
    bc = base["components"] if base else {}
    for name, r in sorted(report["components"].items(), key=lambda kv: -kv[1]["worst"][0]):
        b = bc.get(name)
        g = lambda k: delta(r[k][0], b[k][0] if b else (0 if base else None))
        out.append(f"| {name} | {mb(r['download'][0])}{g('download')} | {mb(r['worst'][0])}{g('worst')} | {mb(r['install'][0])}{g('install')} |")
    for name in sorted(set(bc) - set(report["components"])):
        out.append(f"| ~~{name}~~ | 0 MB ({'−'}{bc[name]['download'][0] / MB:.1f}) | | |")
    out.append("")
    out.append("Download is the bundle zipped, as Apple's App Thinning report counts it; the worst case keeps executable code uncompressed, as FairPlay encryption leaves it. The App Store Connect figure is the final word. How this is measured: `docs/app/size.md`.")
    out.append("")
    out.append("</details>")
    return "\n".join(out) + "\n"


def main():
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("--app", required=True)
    p.add_argument("--link-map")
    p.add_argument("--config", default=os.path.join(HERE, "config.json"))
    p.add_argument("--baseline", help="report JSON from main to compare against")
    p.add_argument("--json")
    p.add_argument("--markdown")
    a = p.parse_args()

    with open(a.config) as f:
        config = json.load(f)
    report = build_report(a.app, a.link_map, config)
    base = None
    if a.baseline and os.path.exists(a.baseline):
        with open(a.baseline) as f:
            base = json.load(f)

    worst = max(report["totals"]["worst"])
    status = 0
    notes = []
    if report["problems"]:
        status = 2
        for prob in report["problems"]:
            print(f"::error title=App size::{prob}")
        notes.append("Broken bundle: " + "; ".join(report["problems"]))
    if worst > config["limit_mb"] * MB:
        status = max(status, 1)
        msg = f"Worst-case download {mb(worst)} is past Apple's {config['limit_mb']} MB cellular limit."
        print(f"::error title=App size::{msg}")
        notes.append(f"**Past the limit.** {msg}")
    elif worst > config["budget_mb"] * MB:
        msg = f"Worst-case download {mb(worst)} is past the {config['budget_mb']} MB budget (docs/app/size.md)."
        print(f"::warning title=App size::{msg}")
        notes.append(f"**Past the budget.** {msg}")
    if base:
        growth = worst - max(base["totals"]["worst"])
        if growth > config["growth_warning_mb"] * MB:
            msg = f"This change adds {mb(growth)} to the worst-case download."
            print(f"::warning title=App size::{msg}")
            notes.append(f"**Big growth.** {msg}")
    verdict = " ".join(notes) or f"Within budget: worst-case download {mb(worst)} of {config['budget_mb']} MB."
    report["verdict"] = verdict

    md = markdown(report, base, config, verdict)
    if a.json:
        with open(a.json, "w") as f:
            json.dump(report, f, indent=2)
    if a.markdown:
        with open(a.markdown, "w") as f:
            f.write(md)
    print(md)
    return status


if __name__ == "__main__":
    sys.exit(main())
