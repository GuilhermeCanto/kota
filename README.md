<p align="center">
  <img src="assets/icon/kota-1024.png" width="128" height="128" alt="Kota app icon">
</p>

<h1 align="center">Kota</h1>

<p align="center">
  <strong>Your AI coding quotas, at the edge of your screen.</strong><br>
  Claude, ChatGPT, Cursor, Copilot and more: how much you've used, when it resets, and what's about to run out.
</p>

<p align="center">
  <a href="https://github.com/GuilhermeCanto/kota/releases/latest/download/Kota.dmg"><img src="https://img.shields.io/badge/Download_for_macOS-Kota.dmg-3FCB8A?style=for-the-badge&logo=apple&logoColor=white" alt="Download Kota for macOS"></a>
</p>

<p align="center">
  <a href="https://github.com/GuilhermeCanto/kota/releases/latest"><img src="https://img.shields.io/github/v/release/GuilhermeCanto/kota?color=3FCB8A&label=release" alt="Latest release"></a>
  <a href="https://github.com/GuilhermeCanto/kota/releases"><img src="https://img.shields.io/github/downloads/GuilhermeCanto/kota/total?color=3FCB8A" alt="Downloads"></a>
  <img src="https://img.shields.io/badge/macOS-15%2B-1A2825" alt="macOS 15 or later">
  <img src="https://img.shields.io/badge/Apple_Silicon_%2B_Intel-universal-1A2825" alt="Universal binary">
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-1A2825" alt="MIT license"></a>
</p>

<p align="center">
  <img src="docs/images/kota.png" width="820" alt="Kota's dashboard, Priority and All Usage tabs, beside the side dock with one usage ring per account">
</p>

---

AI coding plans run on limits you can't see: a 5-hour session, a weekly cap, credits, a spend budget.
You find out you've hit one in the middle of a task. Kota keeps them in view.

A small glass dock sits at the edge of your screen with **one ring per account**. Each ring fills as
you use that plan, **green, then orange, then red**. Hover a ring to see every limit and when it
resets. The limits closest to running out also sit in the **menu bar**, and the **dashboard** sorts
everything by what needs you first.

## Install

1. **[Download Kota.dmg](https://github.com/GuilhermeCanto/kota/releases/latest/download/Kota.dmg)**
   (always the latest version).
2. Open it and drag **Kota** into the ring, onto Applications.
3. Open Kota from Applications. The first time, macOS says it "could not verify" Kota: click
   **Done**, open **System Settings → Privacy & Security**, scroll down, click **Open Anyway** next
   to Kota, confirm with your password or Touch ID, then click **Open**. You only do this once.

Or with [Homebrew](https://brew.sh), which also installs the `kota` command:

```sh
brew install --cask guilhermecanto/tap/kota
```

<details>
<summary><strong>Why does macOS ask before opening Kota?</strong></summary>

Kota isn't signed with an Apple Developer ID and notarized by Apple yet (that costs $99 a year), so
macOS can't vouch for who built it and blocks the first launch. **Open Anyway** in Privacy & Security
tells it you trust this app. On macOS 15 and later, right-click → Open no longer does this; Privacy &
Security is the only way.

Kota is open source: you can read every line it runs, or [build it yourself](#build-from-source).
</details>

**Requirements:** macOS 15 (Sequoia) or later, on Apple Silicon or Intel. The glass look needs
macOS 26 (Tahoe); older versions get a frosted material instead.

**Updating:** download the newest `Kota.dmg` and drag it over the installed copy, or run
`brew upgrade --cask kota`. Your accounts and
settings stay. Releases don't update themselves yet; watch this repository to hear about new ones.

## Features

### Side dock

The heart of Kota. A strip of rings pinned to the left or right edge of the screen, on every Space.

- **One ring per account**, filling green → orange → red as you approach the limit.
- **Hover a ring** for a card with each limit, its value, and when it resets.
- **Resize by dragging** its inner edge. Drag past the smallest size and it folds into a thin handle
  that slides into the edge; drag the handle out to bring it back.
- **Wraps into columns** when you have more accounts than fit on screen.
- **Drag it** up or down the edge. Click a ring to open the dashboard.

See [Side dock](docs/side-dock.md).

### Dashboard

- **Priority** shows only what needs you: limits running out, limits you're burning through too fast,
  weekly limits about to reset mostly unused, and accounts that need attention.
- **All Usage** shows every account and limit, with resets, your pace, and an optional mark where an
  even pace would be.
- **Your layout.** Pin the metrics you care about, hide the rest with a right-click, and drag
  everything into your order.
- **Unify multiple accounts.** Show several Claude or ChatGPT accounts as one card.

See [Dashboard](docs/dashboard.md).

### Menu bar

The limits closest to running out, right in the menu bar, each with its provider's mark and value.
Choose how many to show, or just the app icon. See [Menu bar](docs/menu-bar.md).

### And more

- **Notifications** before a limit runs out, or before a weekly limit resets with most of it unused.
- **Your thresholds.** Choose how much left turns a limit orange or red.
- **Rate-limit resets.** See and spend Claude and ChatGPT resets.
- **Share.** Copy a picture of your usage to the clipboard.
- **Privacy Mode.** Hides your usage and blurs account names while your screen is shared or recorded.
- **Global shortcut** to open the dashboard from anywhere.
- **[Command line](docs/cli.md).** `kota` prints your usage as JSON, for scripts and agents.
- **[Proxy support](docs/proxy.md)** for SOCKS5, HTTP, and HTTPS.

## Supported providers

| Provider | What Kota shows |
|---|---|
| [Claude](docs/providers.md#claude) | Session, weekly, model limits, extra usage, Enterprise spend, rate-limit resets |
| [ChatGPT / Codex](docs/providers.md#chatgpt) | Session, weekly, Spark, extra usage, credits, rate-limit resets, daily tokens |
| [Cursor](docs/providers.md#cursor) | Total and model usage, extra usage, requests, credits, daily spend and tokens |
| [GitHub Copilot](docs/providers.md#copilot) | Credits, extra usage, chat, completions, organization billing, GHE.com |
| [Amp](docs/providers.md#amp) | Agent usage, orb hours, Amp Free, credits |
| [Devin](docs/providers.md#devin) | Daily and weekly quota, extra usage |
| [Grok](docs/providers.md#grok) | Weekly limit, extra usage |
| [Muse Code](docs/providers.md#muse-code) | Session, weekly |
| [Ollama](docs/providers.md#ollama) | Session, weekly, monthly, extra usage, daily usage and tokens |
| [OpenCode](docs/providers.md#opencode) | Session, weekly, monthly |
| [OpenRouter](docs/providers.md#openrouter) | Balance, spend, key limit, budget |
| [Z.ai](docs/providers.md#zai) | Session, weekly, web searches, rate-limit resets |
| [CLIProxyAPI hubs](docs/cliproxyapi.md) | Every Claude, ChatGPT, Devin, and Grok login on a [CLIProxyAPI](https://github.com/router-for-me/CLIProxyAPI) server |

You can add several accounts per provider. Add them from the app's **Accounts** screen; see
[Accounts](docs/accounts.md).

## Privacy

- **No telemetry.** Kota sends no analytics, usage pings, or crash reports.
- **Your credentials stay in your Keychain**, under Kota's own entry.
- **Kota talks only to the providers** you add, through their own APIs, to read your limits, and to
  any CLIProxyAPI hub you add.
- **It never reads other tools' files**, credentials, or logs. You sign in to each account inside Kota.

See [Privacy](docs/privacy.md).

## Documentation

Everything Kota does is written down in [docs/](docs/README.md):
[Dashboard](docs/dashboard.md) ·
[Side dock](docs/side-dock.md) ·
[Menu bar](docs/menu-bar.md) ·
[Accounts](docs/accounts.md) ·
[Providers](docs/providers.md) ·
[Settings](docs/settings.md) ·
[Refreshing](docs/refreshing.md) ·
[Command line](docs/cli.md) ·
[Updates](docs/updates.md) ·
[Proxy](docs/proxy.md) ·
[Privacy](docs/privacy.md)

## Build from source

Kota builds with the Xcode Command Line Tools alone; the full Xcode is optional.

```sh
git clone https://github.com/GuilhermeCanto/kota.git
cd kota
./script/build_and_run.sh      # build and launch the dev app from dist/
```

```sh
swift build                    # debug build
script/test_quiet.sh           # run the tests (needs the full Xcode for XCTest)
```

The dev app has its own bundle identifier, so it runs beside an installed Kota. See
[debugging](docs/debugging.md). To learn the code, read the [architecture overview](docs/architecture.md),
[adding a provider](docs/adding-a-provider.md), and [AGENTS.md](AGENTS.md).

<details>
<summary><strong>Making a DMG</strong></summary>

```sh
KOTA_VERSION=0.1.0 ./script/release.sh
```

Without a Developer ID it signs ad hoc and skips notarization; the DMG lands in `dist/`, along with
`Kota.dmg`, the same file under a fixed name. With `CODESIGN_IDENTITY`, `SPARKLE_PUBLIC_KEY`, and the
`NOTARY_*` variables set, it builds a signed, notarized DMG with automatic updates, as described in
[release.sh](script/release.sh). Pushing a `v*` tag runs the same build on GitHub Actions and
attaches both files to the release.

The script lays out the installer window through Finder, so the first run asks to let your terminal
control Finder. The window's background is drawn by `assets/dmg/render_background.swift`; after
changing it, run `./script/compile_dmg_background.sh`. The app icon works the same way with
`assets/icon/render_icon.swift` and `./script/compile_icon.sh`.
</details>

## Contributing

Issues and pull requests are welcome, especially new providers. Read [CONTRIBUTING.md](CONTRIBUTING.md)
first, and report security issues privately per [SECURITY.md](SECURITY.md).

## Credits and license

Kota is a fork of **[OpenUsage](https://github.com/robinebers/openusage)** by Robin Ebers. It is an
independent project, not affiliated with or endorsed by OpenUsage; see [NOTICE.md](NOTICE.md) for what
Kota changes. Both are released under the [MIT license](LICENSE), which keeps OpenUsage's copyright
notice alongside Kota's.
