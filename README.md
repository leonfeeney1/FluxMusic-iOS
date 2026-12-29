<div align="center">

<img src="LastWave/Resources/Assets.xcassets/FluxLogo.imageset/flux-logo.png" alt="FluxMusic" width="160" />

<h1>FluxMusic</h1>

**A native YouTube Music client for iPhone and iPad, with Lossless addons, synced lyrics and Liquid Glass.**

Version 1.0.0

</div>

---

## Overview

FluxMusic is written in Swift and SwiftUI, with no third-party packages. It is its own app and repository, developed by Starford Dev, and it is based on [LastWave for iOS](https://github.com/Clash-Projects/LastWave-iOS) by Clash Projects, licensed under GPL-3.0 — see [Credits](#credits) and [UPSTREAM_NOTICES.md](UPSTREAM_NOTICES.md).

## Features

<table>
  <tr>
    <td width="50%" valign="top">

#### Playback
- Songs, music videos and podcasts from YouTube Music
- Background playback with Lock Screen and Dynamic Island controls
- Automix and Crossfade, with a live view of both songs' BPM
- Downloads for offline listening
- Sleep timer

</td>
    <td width="50%" valign="top">

#### Audio
- Lossless and Hi-Res through addons
- Falls back to the next best quality when one is missing
- 10-band equalizer
- AutoEQ headphone profiles

</td>
  </tr>
  <tr>
    <td width="50%" valign="top">

#### Lyrics & Discovery
- Synced lyrics from 11 sources, and you choose which
- Translation and romanization
- Share lyrics as cards
- Spotify Canvas and animated covers
- Infinite Radio and song recognition

</td>
    <td width="50%" valign="top">

#### Library & Account
- YouTube Music sync both ways: likes, playlists and history, with your own Home feed
- Spotify sign-in to import playlists and liked songs
- Import playlists from Spotify, Apple Music and YouTube links
- CSV and M3U import, backup and restore
- Your own playlists, liked songs, albums and artists

</td>
  </tr>
  <tr>
    <td width="50%" valign="top">

#### Stats & Social
- Listening stats kept on your device
- Last.fm and ListenBrainz scrobbling
- Jam: listen together with friends

</td>
    <td width="50%" valign="top">

#### Interface
- Light and dark, with colours from the cover
- Liquid Glass on iOS 26
- Home Screen widgets and Live Activities
- Black, white or green app icon

</td>
  </tr>
</table>

---

---

## Getting Started

### Installation

| Platform | Source |
|:---|:---|
| **iPhone / iPad** | [Releases](https://github.com/leonfeeney1/FluxMusic-iOS/releases): unsigned `FluxMusic-<version>.ipa`, **iOS 17 or later** |

There is no App Store release. Install the `.ipa` with **ESign** (merge entitlements), **SideStore**, **AltStore** or another signing tool.

### Quick Setup

1. Open the app and start playing. No account is needed.
2. *(Optional)* In **Settings**, add your addons for Lossless and Hi-Res, connect YouTube Music or Spotify, and pick your headphones.

---

## Building from Source

You need a Mac with **Xcode 26** and [XcodeGen](https://github.com/yonaskolb/XcodeGen).

```bash
git clone https://github.com/leonfeeney1/FluxMusic-iOS.git
cd FluxMusic-iOS
xcodegen generate
open LastWave.xcodeproj
```

Addons that need signed requests refuse a build without the signing secret. If you have it, set `ADDON_CLIENT_SECRET` and run `python3 scripts/embed_secrets.py` before `xcodegen generate`.

How the code is organised: [docs/native-architecture.md](docs/native-architecture.md). Internal target and module names still say LastWave; the app itself is FluxMusic.

---

## Credits

FluxMusic is based on **[LastWave for iOS](https://github.com/Clash-Projects/LastWave-iOS)** by **Clash Projects** and its contributors, which itself builds on:

- **[LastWave-Native](https://github.com/Clash-Projects/LastWave-Native)**: the Android app LastWave is based on
- **[Metrolist](https://github.com/MetrolistGroup/Metrolist)**, **[InnerTubeX](https://github.com/MetrolistGroup/innertubex)** and **[QuackJS](https://github.com/MetrolistGroup/quackjs)**: YouTube playback
- **[AutoEQ](https://github.com/jaakkopasanen/AutoEq)**: headphone measurements
- **[LRCLIB](https://lrclib.net/)**, **[Better Lyrics](https://github.com/better-lyrics/better-lyrics)** and **[LyricsPlus](https://github.com/ibratabian17/YouLyPlus)**: synced lyrics
- Ideas adapted from **[K007-K/BitChord](https://github.com/K007-K/BitChord)** (GPL-3.0)

Licensed under [GPL-3.0](LICENSE). What was adapted from where is in [UPSTREAM_NOTICES.md](UPSTREAM_NOTICES.md).

---

## Disclaimer

FluxMusic is an open-source, non-commercial application developed strictly for educational and research purposes.

- **No Affiliation:** This project is not affiliated with, funded, authorized, endorsed by, or in any way associated with Google LLC, YouTube, YouTube Music, Spotify, Apple Inc., Last.fm, or any of their subsidiaries.
- **Content Delivery:** FluxMusic does not host, store on private servers, or distribute copyrighted media. All playback streams and metadata are resolved directly from public endpoints.
- **Trademarks:** All product names, logos, trademarks, and registered trademarks belong to their respective owners.
