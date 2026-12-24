#!/usr/bin/env python3
# SPDX-License-Identifier: AGPL-3.0-only
"""Which `.claude/rules/` files Claude Code loads for a file, and how many bytes they bring.

A rule with a `paths:` frontmatter list loads when a session reads, writes or edits a file one of
its patterns matches; the patterns are relative to the repo root and Claude Code strips the
frontmatter before loading the rule (https://code.claude.com/docs/en/memory, "Path-specific
rules"). A rule without `paths:` loads in every session and isn't counted here. The patterns are
read as Claude Code's guide writes them: `**` crosses folders, `*` and `?` stay inside one, and
`{a,b}` expands.

    tools/rules/loaded.py <file> [<file> ...]   the rules each file loads, and the bytes
    tools/rules/loaded.py --union <file> ...    the bytes for a session that opens all of them
    tools/rules/loaded.py --check               every view loads the UI and SwiftUI rulebooks, and
                                                every test file the testing one; fails naming each miss
"""
from __future__ import annotations

import argparse
import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
RULES = ROOT / ".claude" / "rules"


def expand(pattern: str) -> list[str]:
    """`{a,b}` alternatives, nested ones included, as plain patterns."""
    depth, start = 0, -1
    for i, ch in enumerate(pattern):
        if ch == "{":
            if depth == 0:
                start = i
            depth += 1
        elif ch == "}" and depth:
            depth -= 1
            if depth == 0:
                head, body, tail = pattern[:start], pattern[start + 1:i], pattern[i + 1:]
                parts, level, last = [], 0, 0
                for j, c in enumerate(body):
                    if c == "{":
                        level += 1
                    elif c == "}":
                        level -= 1
                    elif c == "," and level == 0:
                        parts.append(body[last:j])
                        last = j + 1
                parts.append(body[last:])
                return [e for p in parts for e in expand(head + p + tail)]
    return [pattern]


def regex(pattern: str) -> re.Pattern[str]:
    out, i = "", 0
    while i < len(pattern):
        if pattern.startswith("**/", i):
            out += "(?:.*/)?"
            i += 3
        elif pattern.startswith("**", i):
            out += ".*"
            i += 2
        elif pattern[i] == "*":
            out += "[^/]*"
            i += 1
        elif pattern[i] == "?":
            out += "[^/]"
            i += 1
        else:
            out += re.escape(pattern[i])
            i += 1
    return re.compile(out + r"\Z")


class Rule:
    def __init__(self, name: str, text: str) -> None:
        self.name = name
        lines = text.splitlines(keepends=True)
        self.patterns: list[str] = []
        body_start = 0
        if lines and lines[0].strip() == "---":
            for n, line in enumerate(lines[1:], 1):
                if line.strip() == "---":
                    body_start = n + 1
                    break
                m = re.match(r'\s*-\s*"?([^"]+?)"?\s*$', line)
                if m:
                    self.patterns.append(m.group(1))
        self.bytes = len("".join(lines[body_start:]).encode("utf-8"))
        self.regexes = [regex(p) for pattern in self.patterns for p in expand(pattern)]

    def matches(self, rel: str) -> bool:
        return any(r.match(rel) for r in self.regexes)


def rules() -> list[Rule]:
    return [Rule(p.name, p.read_text(encoding="utf-8")) for p in sorted(RULES.glob("*.md"))]


# A file that declares a type conforming to View, ViewModifier, Shape, Layout or a *Style protocol,
# returns `some View`, or has a preview.
VIEW = re.compile(r"^[ \t]*(?:@\w+[ \t]+)*(?:(?:public|internal|private|fileprivate|final|nonisolated)[ \t]+)*"
                  r"(?:struct|enum|class|actor|extension)[ \t][^{\n]*:[^{\n]*\b(?:View|ViewModifier|Shape|Layout|\w+Style)\b"
                  r"|\bsome[ \t]+View\b|#Preview\b", re.MULTILINE)
TEST = re.compile(r"(^|/)(Tests|UITests)/|^TestSupport/")


def tracked_swift() -> dict[str, str]:
    """Every tracked Swift file, by path, with its text."""
    listed = subprocess.run(["git", "-C", str(ROOT), "ls-files", "-z", "--", "*.swift"],
                            capture_output=True, check=True).stdout.decode("utf-8").split("\0")
    return {rel: (ROOT / rel).read_text(encoding="utf-8", errors="replace") for rel in listed if rel}


def coverage_problems(all_rules: list[Rule], files: dict[str, str]) -> list[str]:
    """A test file that doesn't load testing.md, and a view outside the tests that doesn't load every
    UI and SwiftUI rulebook, each named with the rules it misses."""
    view_books = [r for r in all_rules if r.name.startswith(("ui", "swiftui"))]
    testing = [r for r in all_rules if r.name == "testing.md"]
    problems = []
    for rel in sorted(files):
        if TEST.search(rel):
            needed, what = testing, "a test file"
        elif VIEW.search(files[rel]):
            needed, what = view_books, "a view"
        else:
            continue
        missing = [r.name for r in needed if not r.matches(rel)]
        if missing:
            problems.append(f"{rel}: {what} that doesn't load {', '.join(missing)}: "
                            "add its folder to those rules' paths:")
    return problems


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("files", nargs="*", help="paths relative to the repo root")
    parser.add_argument("--union", action="store_true", help="one session opening every file given")
    parser.add_argument("--check", action="store_true",
                        help="every view loads the UI and SwiftUI rules, every test file the testing rules")
    args = parser.parse_args()
    if args.check:
        problems = coverage_problems(rules(), tracked_swift())
        for problem in problems:
            print(f"error: {problem}")
        return 1 if problems else 0
    if not args.files:
        parser.error("name a file, or pass --check")
    scoped = [r for r in rules() if r.patterns]
    loaded_all: dict[str, Rule] = {}
    for rel in args.files:
        if not (ROOT / rel).is_file():
            print(f"error: {rel} isn't a file in the repo", file=sys.stderr)
            return 1
        loaded = [r for r in scoped if r.matches(rel)]
        loaded_all.update((r.name, r) for r in loaded)
        if not args.union:
            total = sum(r.bytes for r in loaded)
            print(f"{rel}: {total:,} bytes, {len(loaded)} rules")
            for r in loaded:
                print(f"  {r.bytes:>7,}  {r.name}")
    if args.union:
        total = sum(r.bytes for r in loaded_all.values())
        print(f"together: {total:,} bytes, {len(loaded_all)} rules")
        for r in loaded_all.values():
            print(f"  {r.bytes:>7,}  {r.name}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
