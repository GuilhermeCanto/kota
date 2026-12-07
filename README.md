# Kota

Your AI coding quotas, at the edge of your screen.

Kota is a macOS menu-bar app that shows how much of each AI coding plan you've used: session and
weekly limits, credits, and balances. A small glass dock at the side of the screen keeps one ring per
account in view, and the limits closest to running out sit right in the menu bar.

> **Kota is a fork of [OpenUsage](https://github.com/robinebers/openusage)** by Robin Ebers, under the
> MIT license. It is an independent project, not the official OpenUsage, and is not affiliated with or
> endorsed by it. See [NOTICE.md](NOTICE.md).

## Installation

1. Download the latest `Kota-<version>.dmg` from the
   [releases page](https://github.com/GuilhermeCanto/kota/releases/latest).
2. Open it and drag **Kota** to your Applications folder.
3. The first time, **right-click Kota → Open**, then **Open** again. Kota isn't signed with an Apple
   Developer ID yet, so macOS asks once before running it. If it still refuses, open **System
   Settings → Privacy & Security** and click **Open Anyway**.

Requires macOS 15 (Sequoia) or later, on Apple Silicon or Intel.

## Supported Providers

- **[Claude](docs/providers.md#claude)**: session, weekly, model limits, extra usage (Enterprise spend), rate-limit resets
- **[ChatGPT](docs/providers.md#chatgpt)**: session, weekly, Spark, extra usage, credit limit, rate-limit resets, daily tokens
- **[Cursor](docs/providers.md#cursor)**: total usage, model usage, extra usage, requests, credits, daily spend and tokens
- **[Amp](docs/providers.md#amp)**: agent usage, orb hours, Amp Free, credits
- **[Copilot](docs/providers.md#copilot)**: credits, extra usage, chat, completions, organization billing, GitHub Enterprise on GHE.com
- **[Devin](docs/providers.md#devin)**: daily and weekly quota, extra usage
- **[Grok](docs/providers.md#grok)**: weekly limit, extra usage
- **[Muse Code](docs/providers.md#muse-code)**: session, weekly
- **[Ollama](docs/providers.md#ollama)**: session, weekly, monthly, extra usage, daily usage and tokens
- **[OpenCode](docs/providers.md#opencode)**: session, weekly, monthly
- **[OpenRouter](docs/providers.md#openrouter)**: balance, spend, key limit, budget
- **[Z.ai](docs/providers.md#zai)**: session, weekly, web searches, rate-limit resets
- **[CLIProxyAPI hubs](docs/cliproxyapi.md)**: every Claude, ChatGPT, Devin, and Grok login on
  a [CLIProxyAPI](https://github.com/router-for-me/CLIProxyAPI) server

Add your accounts from the app's Accounts screen. Kota never reads other tools' credentials,
files, or logs. See [Accounts](docs/accounts.md).

## Features

- **Side dock.** A small Liquid Glass strip at the left or right edge of the screen, with one ring
  per account. Hover a ring for its limits and resets; fold it into a thin handle when you need the
  room. See [Side dock](docs/side-dock.md).
- **Menu bar.** The limits closest to running out, at a glance.
- **Priority.** What's running low, what's used up, and which accounts need you.
- **All Usage.** Every account and limit in one place, with resets, your pace, and an optional mark
  where an even pace would be.
- **Your layout.** Pin the metrics you care about, hide the rest with a right-click, and drag
  everything into your order.
- **Unify multiple accounts.** Show your Claude or ChatGPT accounts as one card, with one bar per limit.
- **Rate-limit resets.** See and spend Claude and ChatGPT resets.
- **Share.** Copy a picture of your usage to the clipboard.
- **Notifications.** A heads-up before a limit runs out, or before a weekly limit resets with most of
  it unused.
- **Priority limits.** Choose how much left turns a limit orange or red, see limits you're burning
  through too fast while they still have plenty left, and see limits about to reset mostly unused.
- **Global shortcut.** Toggle the panel from anywhere.
- **[Command line](docs/cli.md).** Your usage as JSON, for scripts and agents.
- **[Proxy support](docs/proxy.md).** Route provider requests through a SOCKS5, HTTP, or HTTPS proxy.

## Documentation

How everything works, in [docs/](docs/README.md):

- [Dashboard](docs/dashboard.md)
- [Accounts](docs/accounts.md) and [CLIProxyAPI hubs](docs/cliproxyapi.md)
- [Providers](docs/providers.md)
- [Menu bar](docs/menu-bar.md) and [Side dock](docs/side-dock.md)
- [Settings](docs/settings.md)
- [Refreshing](docs/refreshing.md)
- [Command line](docs/cli.md)
- [Updates](docs/updates.md)
- [Proxy](docs/proxy.md)
- [Privacy](docs/privacy.md): Kota sends no telemetry

## License

[MIT](LICENSE). Kota keeps OpenUsage's copyright notice alongside its own.

---

## Build from source

Kota builds with the Xcode Command Line Tools alone; the full Xcode is optional.

```sh
swift build                    # debug build
./script/build_and_run.sh      # build and launch the dev app from dist/
script/test_quiet.sh           # run the tests (needs the full Xcode for XCTest)
```

The dev app has its own bundle identifier, so it runs beside an installed Kota. See
[debugging](docs/debugging.md). To learn the code, read the [architecture overview](docs/architecture.md),
[adding a provider](docs/adding-a-provider.md), and [AGENTS.md](AGENTS.md).

### Making a DMG

```sh
KOTA_VERSION=0.1.0 ./script/release.sh
```

Without a Developer ID it signs ad hoc and skips notarization; the DMG lands in `dist/`. With
`CODESIGN_IDENTITY`, `SPARKLE_PUBLIC_KEY`, and the `NOTARY_*` variables set, it builds a signed,
notarized DMG with automatic updates, as described in [release.sh](script/release.sh).

The script lays out the installer window through Finder, so the first run asks to let your terminal
control Finder. The window's background is drawn by `assets/dmg/render_background.swift`; after
changing it, run `./script/compile_dmg_background.sh`. The app icon works the same way with
`assets/icon/render_icon.swift` and `./script/compile_icon.sh`.

## Contributing

Issues and pull requests are welcome. Read [CONTRIBUTING.md](CONTRIBUTING.md) first, and report
security issues privately per [SECURITY.md](SECURITY.md).
