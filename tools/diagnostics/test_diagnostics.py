# SPDX-License-Identifier: AGPL-3.0-only
"""Tests for the problem-report scripts: python3 -m unittest discover -s tools/diagnostics"""
from __future__ import annotations

import json
import tempfile
import unittest
from pathlib import Path

import report_issue
import reports

FIXTURES = Path(__file__).resolve().parents[2] / "Packages/Diagnostics/Tests/DiagnosticsTests/Fixtures"


class SignatureTests(unittest.TestCase):
    def test_fnv_matches_swift(self):
        # The same vectors as the Swift package's SignatureTests.
        self.assertEqual(reports.fnv1a64(""), "cbf29ce484222325")
        self.assertEqual(reports.fnv1a64("hang|x+0x1"), "853f80ef9fb4c029")

    def test_real_report_offsets(self):
        found = reports.load(FIXTURES / "third_party/meter/real_report.json")
        self.assertEqual([r.diagnostic.kind for r in found], ["crash", "crash"])
        trap = found[0].diagnostic
        self.assertTrue(trap.quirk)
        frames = trap.top_frames()
        self.assertGreater(len(frames), 10)
        self.assertTrue(all(f.offset(True) < 0x1000_0000 for f in frames))
        self.assertTrue(trap.signature_basis().startswith("crash|exc=6|sig=5|"))

    def test_damaged_payload(self):
        found = reports.load(FIXTURES / "damaged.json")
        self.assertEqual([r.diagnostic.kind for r in found], ["crash", "hang"])
        self.assertEqual(found[1].diagnostic.top_frames(), [])

    def test_report_file_round_trip(self):
        payload = json.loads((FIXTURES / "simulated-current.json").read_text())
        crash = payload["crashDiagnostics"][0]
        report = {"diagnostic": {"kind": "crash", "raw": crash}, "title": "Thingforge quit unexpectedly on Prepare",
                  "context": {"appVersion": "0.1.0", "appBuild": "42", "screen": "prepare",
                              "appBinaryUUID": "8C1A7F5E-2B44-4C55-9A21-0E6F3B2D7C10"}}
        with tempfile.NamedTemporaryFile("w", suffix=".json", delete=False) as f:
            json.dump(report, f)
        (r,) = reports.load(f.name)
        self.assertEqual(r.summary, "Thingforge quit unexpectedly on Prepare")
        self.assertIn("objc=NSRangeException", r.diagnostic.signature_basis())
        rows = [{"binaryUUID": "8C1A7F5E-2B44-4C55-9A21-0E6F3B2D7C10", "symbol": "Plate.add() (in Forge) (Plate.swift:12)"}]
        a = report_issue.symbol_signature(r, rows)
        rows[0]["symbol"] = "Plate.add() (in Forge) (Plate.swift:40)"
        self.assertEqual(a, report_issue.symbol_signature(r, rows))
        self.assertTrue(a.startswith("sym-"))
        text = report_issue.body(r, [a, r.diagnostic.signature()], rows, "{}")
        self.assertIn(f"<!-- problem-report-signature: {a} -->", text)
        self.assertIn("| prepare |", text)


if __name__ == "__main__":
    unittest.main()
