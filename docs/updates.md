# Updates

Kota can update itself with [Sparkle](https://sparkle-project.org), verifying every update before
installing it.

> **Current releases don't update themselves.** Until Kota is signed with an Apple Developer ID, its
> releases ship with updates off, and **Check for Updates…** stays disabled. To update, download the
> newest [Kota.dmg](https://github.com/GuilhermeCanto/kota/releases/latest/download/Kota.dmg) and drag
> it over the installed copy, or run `brew upgrade --cask kota` if you installed with Homebrew. Your
> accounts and settings stay. Watch the repository's releases to hear
> about new versions. The rest of this page describes signed builds.

- **Automatic checks.** About once an hour. A found update shows an **Update Available** banner at the
  top of the panel. Click **Install Update** to open the update window, which lists what's new in that
  version. Closing the banner hides it and the menu bar's update dot. Until Kota restarts, or you
  answer the update in the window **Check for Updates…** opens, no automatic check runs. After a
  restart, the next check that finds the update shows the banner again.
- **Manual check.** **Check for Updates…** in the dashboard's **⋯** menu or in **Settings → General → Updates**.
- **Turn it off.** **Settings → General → Updates → Check Automatically** stops the background checks.
  Manual checks still work.
- Kota shows a Dock icon while the update window is open, then hides it again.

## Beta updates

**Settings → General → Updates → Beta Updates** adds pre-release builds on top of stable releases. Turn
it off to go back to stable only. You stay on your current version until the next stable release catches up.

## Where updates come from

- Builds come from Kota's GitHub releases. The appcast is
  `https://guilhermecanto.github.io/kota/appcast.xml`.
- Each download is notarized by Apple and signed by Kota. The app refuses anything that doesn't match.
- Only the official release build updates. Local developer builds don't.
