# Problem-report tools

For reports people send from Settings › Help › Problem reports ([`docs/app/problem-reports.md`](../../docs/app/problem-reports.md), forge D-60). Python 3 standard library only; `symbolicate.py` needs macOS with Xcode's command-line tools.

| Script | What |
|---|---|
| [`symbolicate.py`](symbolicate.py) | Names the report's frames in our binaries: finds the dSYM whose UUID matches each frame (`dwarfdump --uuid`), adds the offset to its `__TEXT` address and asks `atos`. dSYMs come from `--dsyms DIR` (an archive's `dSYMs` folder or a zip) or the tester release (`--release ios-v0.1.0`, or by default the report's version), where the Tester release workflow puts `Thingforge-<version>-<build>-dSYMs.zip`. `--json OUT` keeps the result for `report_issue.py` |
| [`report_issue.py`](report_issue.py) | Files the report in `h3ckman/forge-ios`: comments on the issue that has its signature, or opens a `type:bug` issue through forge's `track.py` (D-37) with the summary, context, frames and raw report. Dry run unless `--apply` |
| [`reports.py`](reports.py) | Shared reading: report files and raw MetricKit payloads, the frames, the signature (the same FNV-1a over the same basis as the Diagnostics package) |
| [`test_diagnostics.py`](test_diagnostics.py) | `python3 -m unittest discover -s tools/diagnostics` |

A typical round, from the report someone emailed:

```bash
python3 tools/diagnostics/symbolicate.py ~/Downloads/Thingforge-crash-2026-12-12-1a2b3c4d.json --json /tmp/sym.json
```

```bash
python3 tools/diagnostics/report_issue.py ~/Downloads/Thingforge-crash-2026-12-12-1a2b3c4d.json --symbolicated /tmp/sym.json --apply
```

**Signatures:** the app's signature is binary UUID + offset of the top five frames, so it changes with every build. Once symbolicated, `report_issue.py` also computes `sym-…` from the function names in our own binaries (line numbers dropped), which holds across builds; issues carry both as hidden markers, and either finds the issue.

Apple's own frames aren't named here: their symbols aren't in our dSYMs. Xcode's Organizer names them for reports shared through Apple.
