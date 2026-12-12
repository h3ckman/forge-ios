# Meter's test payloads

MetricKit payloads from [ChimeHQ/Meter](https://github.com/ChimeHQ/Meter) (`Tests/MeterTests/Resources` at commit `2d5c5c261047f4fa5277e67d115a0864cd6d3052`), BSD 3-Clause, copyright 2020 Chime ([`LICENSE`](LICENSE)). Copied unchanged as test data; none of Meter's code is used.

| File | What it is |
|---|---|
| `real_report.json` | Two real crashes from iOS 14.0.1: a trap (`EXC_BREAKPOINT`/`SIGTRAP`) and a bad access, with deep call stacks and load addresses where offsets belong |
| `ios_uncaugh_exception_payload.json` | A real crash from an uncaught exception on iOS 14.0.1 |
| `xcode_simulated.json` | Xcode's Simulate MetricKit Payloads output for iOS 14 |
| `xcode_simulated_macOS_13.json` | The same on macOS 13, with `appLaunchDiagnostics` and `bundleIdentifier` |
