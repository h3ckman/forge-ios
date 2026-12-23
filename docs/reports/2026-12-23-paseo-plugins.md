# Paseo: how it works, its iOS app and its plug-ins (2026-12-23)

A frozen record of Paseo, an App Store app whose plug-ins download and run JavaScript inside the iPhone app without an app update. It's read here as precedent for Thingforge: what Apple accepts, and how Paseo keeps plug-ins safe. What it means for us is in forge [`docs/research/plugins-and-downloaded-code.md`](https://github.com/h3ckman/forge/blob/main/docs/research/plugins-and-downloaded-code.md), and Apple's rules for our app are in [`../store/plug-ins-and-generated-content.md`](../store/plug-ins-and-generated-content.md).

Written by Alex on 2026-12-23, from Paseo's own source and docs at release [v0.22.4](https://github.com/getpaseo/paseo/releases/tag/v0.22.4) (tag commit `c0accf5796c054f3c5a7efb20db2e85ea9af049e`, 2026-12-22), and adapted here. Source links point at that tag, so they keep showing what this record describes. Facts marked *(earlier survey)* come from an earlier survey and weren't re-checked against the source.

## The short answer
1. **What it is.** Paseo is a free, open-source (Apache-2.0) program that runs on a Mac as a background server, the *daemon*, and starts and supervises coding agents. Native iPhone, iPad and Android apps, a web app, an Electron desktop app and a CLI are all clients of that one daemon, over one WebSocket protocol.
2. **Why its plug-ins are a precedent.** An App Store app downloads user-interface code from a server *you* run and executes it, with no app update.
   - Paseo stays inside Apple's rules: it runs only JavaScript, offers only components already built into the app, exposes no native APIs, and asks on each device before any plug-in's code runs.
   - On the Mac, plug-ins get a typed contract (Zod schemas checked at both ends), lifecycle hooks, and the power to add agent providers, inject per-session environment, wrap launches, add notifications and add whole screens.

## What Paseo is
| | |
| --- | --- |
| Repository | [getpaseo/paseo](https://github.com/getpaseo/paseo), a TypeScript monorepo |
| Site and docs | [paseo.sh](https://paseo.sh/), [docs](https://paseo.sh/docs), [plug-ins](https://paseo.sh/plugins), [plug-in docs](https://paseo.sh/docs/plugins) |
| Maker | Mohamed Boudra ([LICENSE](https://github.com/getpaseo/paseo/blob/v0.22.4/LICENSE)) |
| License | Apache-2.0, except third-party parts under their own licenses |
| Version read | 0.22.4, every package versioned together |
| Runtime | Node.js 22.16 or later for the daemon and CLI |
| Activity | Releases almost daily, plus nightly pre-releases; about 28.7k stars *(earlier survey)* |

## Architecture
Paseo's own summary is in [docs/architecture.md](https://github.com/getpaseo/paseo/blob/v0.22.4/docs/architecture.md).

```mermaid
flowchart TB
    subgraph clients["Clients"]
        phone["iPhone, iPad, Android<br/>(Expo app)"]
        web["Web app"]
        desktop["Desktop<br/>(Electron)"]
        cli["CLI"]
    end

    subgraph mac["The Mac"]
        daemon["Paseo daemon<br/>Node.js, 127.0.0.1:6767"]
        worker["Terminal worker<br/>(PTYs)"]
        plugins["Plug-in subprocesses"]
        agents["Coding agents"]
        store[("~/.paseo<br/>config, agents, paseo.db")]
    end

    relay["Paseo relay<br/>(optional, off by default)"]

    phone -->|"WebSocket, direct"| daemon
    phone -.->|"encrypted, if enabled"| relay
    relay -.-> daemon
    web --> daemon
    desktop -->|"manages and connects"| daemon
    cli --> daemon
    daemon --> agents
    daemon --> worker
    daemon --> plugins
    daemon --> store
```

**The daemon** (`packages/server`) spawns and manages agent processes, streams their output, runs git operations for diffs, hosts an MCP server, runs scheduled agents, and optionally serves the web app itself.
- **Storage:** everything lives under `$PASEO_HOME`, `~/.paseo` by default. `config.json` is validated strictly and refuses unknown keys ([configuration reference](https://github.com/getpaseo/paseo/blob/v0.22.4/public-docs/reference/configuration.md)).
- **Terminals** run in a separate worker process that survives daemon restarts, crashes and upgrades.
- **Providers:** each agent type is an adapter, and a generic Agent Client Protocol (ACP) adapter takes others.

**The protocol** (`packages/protocol`) is one WebSocket per client, carrying JSON messages and small binary frames.
- **Handshake:** the client sends `hello` with its type (`mobile`, `browser`, `cli` or `mcp`), protocol version and capabilities. The daemon answers with its ID, version and feature flags.
- **Compatibility:** schemas are append-only. Fields are added, never removed or made required, and new values are only sent to clients that advertise support.
- **Liveness:** clients ping every 10 seconds. When the phone app comes back to the foreground it runs two 5-second checks and reconnects at once if they fail, because iOS freezes the app's JavaScript in the background.
- **Back-pressure:** any socket more than 8 MiB behind is cut off on its own, without disturbing the client's other sockets.

**The relay** (`packages/relay`) reaches a daemon behind a firewall without opening a port. Daemon and client negotiate an end-to-end encrypted Noise `NK` session, so the relay only forwards encrypted bytes; pairing by QR code gives the client the daemon's public key. New installs keep the relay off until you agree to pairing.

## The iOS app
The iPhone and iPad app is the same codebase as the Android and web apps (`packages/app`), built with Expo.

| Part | What it uses |
| --- | --- |
| Framework | Expo SDK 57, React Native 0.86.3 with the New Architecture, React 19.2.3, the Hermes JavaScript engine |
| Navigation | Expo Router, with routes per host such as `/h/[serverId]/agent/[agentId]` |
| Styling and drawing | react-native-unistyles, Reanimated, Skia |
| Terminal | xterm keeps the terminal state in JavaScript; a native Swift view paints the cells |
| Local data | A cache of workspaces, agents and timelines, so it shows the last known state before reconnecting |
| Notifications | expo-notifications, sent through Expo's push service; "Hide notification previews" (since 0.22.4) removes message text and file paths |
| App ID | `sh.paseo` (nightly `sh.paseo.nightly`) |

- **Hosts:** the app keeps a list of daemons and connects to several at once, each by a direct WebSocket or through the relay.
- **Sign-in:** a daemon password, stored on the Mac as a bcrypt hash.
- **In the background:** iOS suspends the app's JavaScript, so the app reconnects when it returns and catches up through the daemon's timeline (live events for speed, fetched history for correctness).
- **On the App Store** *(earlier survey)*: free, privacy label "Data Not Collected", iOS 16.4 or later.

## Security model
- **Network:** the daemon listens on `127.0.0.1:6767` by default and accepts only `localhost`, `*.localhost` and IP addresses as host names unless configured. Its own docs say direct connections aren't encrypted, so they belong on loopback or a private network.
- **Password:** a bcrypt hash with login backoff.
- **Relay:** off for new installs; end-to-end encrypted when on.
- **Plug-ins:** unsandboxed on both sides (below). Off by default, except the built-in ones, which are always on.

## Plug-ins
Paseo's plug-in docs are long and precise: [docs/plugins.md](https://github.com/getpaseo/paseo/blob/v0.22.4/docs/plugins.md) (the design, about 1,200 lines) and [public-docs/reference/plugins.md](https://github.com/getpaseo/paseo/blob/v0.22.4/public-docs/reference/plugins.md) (the author API, about 5,300 lines). This section is the map.

### What a plug-in is
A folder, a Git repository or a registry entry, with:

| File or folder | Holds |
| --- | --- |
| `paseo-plugin.json` | The manifest: `id`, the Paseo versions it needs (`"requirements": {"paseo": ">=0.8.0"}`), and optional `build` steps |
| `index.server.ts` and `server/` | Code that runs on the Mac: Node APIs, files, processes, credentials, RPC handlers |
| `index.client.tsx` and `client/` | Code that runs inside every connected app: React and React Native components, hooks, callbacks |
| `shared/` | Zod contracts and plain values both sides use |

- Each entry default-exports one function that registers contributions and returns a cleanup function.
- Paseo compiles the TypeScript itself with esbuild and supplies the runtime modules (its SDK, React, React Native, Zod, TanStack Query), so a plug-in needs no `npm install` to run.
- The compiler enforces the split: server code can't import React, client code can't import Node modules, shared code can't import either side, and a forbidden import fails the build rather than being stubbed out.

### Where plug-in code runs
```mermaid
flowchart LR
    subgraph mac["The Mac"]
        daemon["Daemon"]
        sub["Plug-in subprocess<br/>index.server.ts"]
        builtin["Built-in plug-ins<br/>(inside the daemon)"]
    end
    subgraph phone["iPhone"]
        app["Paseo app<br/>runs index.client.tsx"]
    end
    daemon -->|"fork, IPC"| sub
    daemon --> builtin
    daemon -->|"compiled client bundle<br/>+ SHA-256"| app
    app -->|"typed RPC, subscriptions"| daemon
    daemon -->|"forwards"| sub
```

- **On the Mac:** each plug-in's server side runs in its own Node process, started with `child_process.fork` and an IPC channel ([runtime.ts](https://github.com/getpaseo/paseo/blob/v0.22.4/packages/server/src/server/plugins/runtime.ts)). It gets its own daemon session and the same API the app uses. It is **not sandboxed**: it runs with the user's access to files, processes and the network.
- **In the app:**
  - The daemon compiles the client side into one JavaScript bundle. The app downloads it, caches it keyed by plug-in ID and the daemon's SHA-256, and checks the stored copy against that hash before reusing it.
  - It runs the bundle with `new Function` inside the app's own JavaScript engine, handing it the app's copies of React, React Native, the SDK, Zod and TanStack Query ([evaluate.ts](https://github.com/getpaseo/paseo/blob/v0.22.4/packages/app/src/plugins/evaluate.ts)).
  - **No native code is ever downloaded.** Crashes inside plug-in code are caught and reported against that plug-in ([uncaught-errors.ts](https://github.com/getpaseo/paseo/blob/v0.22.4/packages/app/src/plugins/uncaught-errors.ts)).
- **Consent on each device:** before any plug-in's app code runs, the app asks "Allow plugin in this app?", warning that it runs unsandboxed and can reach your connected hosts.
  - The answer is stored per host and plug-in, and the check fails closed: nothing runs before you answer ([execution-approval/store.ts](https://github.com/getpaseo/paseo/blob/v0.22.4/packages/app/src/plugins/execution-approval/store.ts)).
  - A setting, "Run plugins without asking", skips the question for every host. A declined plug-in still runs on the Mac; only its app code is blocked.
- **Built-in plug-ins** run inside the daemon itself and are always on.

### Turning plug-ins on, and trust
- **Off by default.** Installed plug-ins run only when `pluginsEnabled` is `true` (the app's "Enable plugins"); `paseo reload` applies a change without restarting.
- **Paseo's own rule:** never enable plug-ins on a user's behalf without explicit permission, and say first that they are trusted, unsandboxed code.
- **Required plug-ins:** `paseo plugin require ID` makes a plug-in a hard dependency. The daemon won't start without it, and shuts down if it exits, for plug-ins whose job must never silently stop.
- **Logs:** `paseo plugin logs ID` shows a plug-in's recent output; Paseo warns that it can contain secrets.

### Where plug-ins come from
| Source | How | Updates |
| --- | --- | --- |
| A folder | `paseo plugin install /path` | Explicit reload |
| Git | `paseo plugin install git:owner/repo` | Resolves the default branch and asks for approval |
| The registry | `paseo plugin add owner/slug`, browsable at [paseo.sh/plugins](https://paseo.sh/plugins) | Installs the registry's reviewed artifact and its approved pin |
| A private registry | `host/owner/slug`, with a bearer token | Same as the registry |

- Updates are previewed and applied in two steps, and a failed update leaves the running version untouched.
- npm lifecycle scripts are turned off when fetching a plug-in. Build steps are declared as argument lists and run without a shell.
- The registry's format is an open protocol ([PROTOCOL.md](https://github.com/getpaseo/plugins/blob/main/PROTOCOL.md)). Registry descriptions are treated as untrusted: no raw HTML, HTTPS-only links and images.

### What a plug-in can add
**In the app:** full screens and sidebar items; workspace and file panels; chat renderers, composer items and slash commands; Command Center items, actions and shortcuts; themes, translations and settings screens; HTML in a sandboxed frame with a content security policy; handlers for its notifications.

The app owns the frame of every surface: its route, header, icon checks, error boundary and theme. The plug-in owns only the body, drawn with the app's own components and colors, so it works on phones and desktops and in every theme.

**On the Mac:**
- typed RPC handlers and subscriptions, validated with Zod at both ends;
- lifecycle hooks before or after workspace, worktree, agent, terminal and command events (the [hook list](https://github.com/getpaseo/paseo/blob/v0.22.4/public-docs/reference/plugins.md#hook-list));
- new agent types and launch wraps, which fail closed;
- agent tools and MCP servers;
- rate-limited notifications: titles up to 160 characters, bodies up to 500, at most a burst of 10, then one every 6 seconds per plug-in;
- usage sources, tunnel providers and worktree managers.

v0.22.4 ships 21 built-in plug-ins ([builtin/index.ts](https://github.com/getpaseo/paseo/blob/v0.22.4/packages/server/src/server/plugins/builtin/index.ts)), and [plugin-examples/](https://github.com/getpaseo/paseo/tree/v0.22.4/plugin-examples) has 33 more, each showing one surface.

## Why it's a precedent
1. **Downloaded app code on iOS, within Apple's rules.**
   - Apple's guideline 2.5.2 forbids downloading code that adds or changes an app's features.
   - Guideline 4.7 allows HTML5 and JavaScript mini apps and plug-ins that the developer takes responsibility for, as long as the app exposes no native APIs to them without Apple's permission (4.7.2).
   - Paseo fits that shape and is on the App Store. Apple's reasoning about Paseo specifically isn't public. The rules in full: [`../store/plug-ins-and-generated-content.md`](../store/plug-ins-and-generated-content.md).
2. **The server decides what the phone shows.** Plug-ins live on the Mac, not in the app. Install one there and every connected phone offers it, after asking, with no App Store update.
3. **Contract-first.** Every call between app and plug-in is a contract checked at both ends; the protocol is append-only; each manifest declares the versions it supports.
4. **Honest about trust.** Its docs say plainly that plug-ins are unsandboxed, and that installing one means trusting its code and its future updates.

## Sources
Read in the repository at tag v0.22.4:
- [README](https://github.com/getpaseo/paseo/blob/v0.22.4/README.md), [LICENSE](https://github.com/getpaseo/paseo/blob/v0.22.4/LICENSE), [docs/architecture.md](https://github.com/getpaseo/paseo/blob/v0.22.4/docs/architecture.md)
- [docs/plugins.md](https://github.com/getpaseo/paseo/blob/v0.22.4/docs/plugins.md), [public-docs/reference/plugins.md](https://github.com/getpaseo/paseo/blob/v0.22.4/public-docs/reference/plugins.md), [public-docs/reference/configuration.md](https://github.com/getpaseo/paseo/blob/v0.22.4/public-docs/reference/configuration.md)
- Code: [plug-in runtime](https://github.com/getpaseo/paseo/blob/v0.22.4/packages/server/src/server/plugins/runtime.ts), [built-in list](https://github.com/getpaseo/paseo/blob/v0.22.4/packages/server/src/server/plugins/builtin/index.ts), [app evaluator](https://github.com/getpaseo/paseo/blob/v0.22.4/packages/app/src/plugins/evaluate.ts), [error handling](https://github.com/getpaseo/paseo/blob/v0.22.4/packages/app/src/plugins/uncaught-errors.ts), [per-device approval](https://github.com/getpaseo/paseo/blob/v0.22.4/packages/app/src/plugins/execution-approval/store.ts)

Elsewhere: [paseo.sh](https://paseo.sh/), [paseo.sh/plugins](https://paseo.sh/plugins), [paseo.sh/docs/plugins](https://paseo.sh/docs/plugins); [Apple's App Review Guidelines](https://developer.apple.com/app-store/review/guidelines/), 2.5.2 and 4.7.
