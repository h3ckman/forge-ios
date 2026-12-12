# SPDX-License-Identifier: AGPL-3.0-only
"""Reading Thingforge problem reports and MetricKit payloads (forge D-60).

Shared by symbolicate.py and report_issue.py. Mirrors the Diagnostics package's rules:
the blamed thread's heaviest path, load addresses written as offsets on iOS 14/15, and the
FNV-1a signature over the same basis text, so a signature computed here matches the app's.
"""
from __future__ import annotations

import json
from dataclasses import dataclass, field
from pathlib import Path

KINDS = {
    "crashDiagnostics": "crash",
    "hangDiagnostics": "hang",
    "cpuExceptionDiagnostics": "cpuException",
    "diskWriteExceptionDiagnostics": "diskWriteException",
    "appLaunchDiagnostics": "appLaunch",
}
FRAME_COUNT = 5
QUIRK_OS = ("iPhone OS 14", "iPhone OS 15", "iOS 14", "iOS 15", "iPadOS 14", "iPadOS 15", "macOS 12", "Mac OS X 12")


def fnv1a64(text: str) -> str:
    h = 0xCBF29CE484222325
    for b in text.encode("utf-8"):
        h ^= b
        h = (h * 0x100000001B3) & 0xFFFFFFFFFFFFFFFF
    return f"{h:016x}"


def _int(v):
    if isinstance(v, bool) or v is None:
        return None
    if isinstance(v, int):
        return v
    if isinstance(v, float) and v.is_integer():
        return int(v)
    if isinstance(v, str):
        t = v.strip().lower()
        try:
            return int(t, 16) if t.startswith("0x") else int(t)
        except ValueError:
            return None
    return None


@dataclass
class Frame:
    uuid: str | None
    name: str | None
    address: int | None
    raw_offset: int | None
    samples: int | None
    subframes: list["Frame"] = field(default_factory=list)

    @staticmethod
    def parse(j) -> "Frame":
        j = j if isinstance(j, dict) else {}
        uuid = j.get("binaryUUID")
        return Frame(
            uuid=uuid.upper() if isinstance(uuid, str) and len(uuid) == 36 else None,
            name=j.get("binaryName") if isinstance(j.get("binaryName"), str) else None,
            address=_int(j.get("address")),
            raw_offset=_int(j.get("offsetIntoBinaryTextSegment")),
            samples=_int(j.get("sampleCount")),
            subframes=[Frame.parse(s) for s in j.get("subFrames") if isinstance(s, dict)] if isinstance(j.get("subFrames"), list) else [],
        )

    def offset(self, quirk: bool) -> int | None:
        v = self.raw_offset
        if v is None or self.address is None:
            return v
        looks_like_load = v > 0x1_0000_0000 and v <= self.address and self.address - v < 0x8000_0000
        if (quirk or looks_like_load) and v <= self.address:
            return self.address - v
        return v


@dataclass
class Diagnostic:
    kind: str
    raw: dict
    meta: dict

    @property
    def os_version(self) -> str:
        return str(self.meta.get("osVersion") or "")

    @property
    def quirk(self) -> bool:
        return self.os_version.startswith(QUIRK_OS)

    def top_frames(self) -> list[Frame]:
        tree = self.raw.get("callStackTree")
        tree = tree if isinstance(tree, dict) else {}
        stacks = tree.get("callStacks")
        stacks = [s for s in stacks if isinstance(s, dict)] if isinstance(stacks, list) else []
        if not stacks:
            return []
        stack = next((s for s in stacks if s.get("threadAttributed") in (True, 1, "true")), stacks[0])
        roots = stack.get("callStackRootFrames")
        roots = [Frame.parse(f) for f in roots if isinstance(f, dict)] if isinstance(roots, list) else []
        if not roots:
            return []

        def heaviest(frames):
            best = frames[0]
            for f in frames[1:]:
                if (f.samples or 0) > (best.samples or 0):
                    best = f
            return best

        frame = heaviest(roots)
        path = [frame]
        while frame.subframes and len(path) < 512:
            frame = heaviest(frame.subframes)
            path.append(frame)
        return path

    def signature_basis(self) -> str:
        parts = [self.kind]
        if self.kind == "crash":
            exc, sig = _int(self.meta.get("exceptionType")), _int(self.meta.get("signal"))
            parts.append(f"exc={exc if exc is not None else '-'}")
            parts.append(f"sig={sig if sig is not None else '-'}")
            reason = self.meta.get("exceptionReason")
            if isinstance(reason, dict) and isinstance(reason.get("exceptionName"), str):
                parts.append(f"objc={reason['exceptionName']}")
        frames = [f for f in self.top_frames() if f.uuid or f.name][:FRAME_COUNT]
        for f in frames:
            binary = f.uuid.lower() if f.uuid else (f.name or "?")
            off = f.offset(self.quirk)
            parts.append(f"{binary}+{hex(off) if off is not None else '?'}")
        return "|".join(parts)

    def signature(self) -> str:
        return fnv1a64(self.signature_basis())


@dataclass
class Report:
    """One diagnostic, from a Thingforge report file or a raw MetricKit payload."""
    diagnostic: Diagnostic
    data: dict  # the whole report file, or {} for a raw payload
    occurred_at: str | None

    @property
    def context(self) -> dict:
        return self.data.get("context") or {}

    @property
    def summary(self) -> str:
        return str(self.data.get("title") or _default_summary(self.diagnostic))

    @property
    def app_version(self) -> str | None:
        return (self.diagnostic.meta.get("appVersion") or self.context.get("appVersion")) or None

    @property
    def app_build(self) -> str | None:
        return (self.diagnostic.meta.get("appBuildVersion") or self.context.get("appBuild")) or None


def _default_summary(d: Diagnostic) -> str:
    return {
        "crash": "Thingforge quit unexpectedly",
        "hang": "Thingforge stopped responding",
        "appLaunch": "Thingforge was slow to launch",
        "cpuException": "Thingforge used a lot of processor time",
        "diskWriteException": "Thingforge wrote a lot to storage",
    }.get(d.kind, "Thingforge problem report")


def load(path: str | Path) -> list[Report]:
    """Every diagnostic in a report file (one) or a raw MetricKit payload (any number)."""
    data = json.loads(Path(path).read_text())
    if isinstance(data, dict) and isinstance(data.get("diagnostic"), dict):
        d = data["diagnostic"]
        raw = d.get("raw") if isinstance(d.get("raw"), dict) else {}
        meta = raw.get("diagnosticMetaData")
        diag = Diagnostic(kind=str(d.get("kind") or "crash"), raw=raw, meta=meta if isinstance(meta, dict) else {})
        return [Report(diag, data, data.get("occurredAt"))]
    if not isinstance(data, dict):
        raise ValueError(f"{path}: neither a problem report nor a MetricKit payload")
    out = []
    for key, kind in KINDS.items():
        entries = data.get(key)
        entries = entries if isinstance(entries, list) else ([entries] if isinstance(entries, dict) else [])
        for e in entries:
            if isinstance(e, dict):
                meta = e.get("diagnosticMetaData")
                out.append(Report(Diagnostic(kind, e, meta if isinstance(meta, dict) else {}), {}, data.get("timeStampEnd")))
    return out
