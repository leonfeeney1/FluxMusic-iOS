<div align="center">

<img src="https://capsule-render.vercel.app/api?type=waving&color=0:0F4C3A,55:10B981,100:F5B829&height=190&section=header&text=FluxMusic&fontSize=72&fontColor=ffffff&fontAlignY=38&desc=Your%20music.%20In%20full%20flow.&descAlignY=58&descSize=20" alt="FluxMusic" width="100%" />

<img src="LastWave/Resources/Assets.xcassets/FluxLogo.imageset/flux-logo.png" alt="FluxMusic logo" width="168" />

# FluxMusic

### A native music player for iPhone & iPad — Lossless addons, word-by-word lyrics, Wrapped, Automix and Liquid Glass.

<p>
  <a href="https://github.com/leonfeeney1/FluxMusic-iOS/releases/latest"><img alt="Latest release" src="https://img.shields.io/github/v/release/leonfeeney1/FluxMusic-iOS?style=for-the-badge&color=10B981&labelColor=0B0F0D" /></a>
  <img alt="iOS 17+" src="https://img.shields.io/badge/iOS-17%2B-000000?style=for-the-badge&logo=apple&logoColor=white&labelColor=0B0F0D" />
  <img alt="Swift" src="https://img.shields.io/badge/Swift-SwiftUI-F05138?style=for-the-badge&logo=swift&logoColor=white&labelColor=0B0F0D" />
  <a href="LICENSE"><img alt="GPL-3.0" src="https://img.shields.io/badge/License-GPL--3.0-F5B829?style=for-the-badge&labelColor=0B0F0D" /></a>
</p>

<p>
  <a href="https://github.com/leonfeeney1/FluxMusic-iOS/releases/latest"><strong>⬇ Download the latest IPA</strong></a>
  &nbsp;·&nbsp;
  <a href="#-install"><strong>Install guide</strong></a>
  &nbsp;·&nbsp;
  <a href="#-features"><strong>Features</strong></a>
  &nbsp;·&nbsp;
  <a href="#-faq"><strong>FAQ</strong></a>
</p>

<sub>Free · Open source · No ads · No account required to start listening</sub>

</div>

---

> **FluxMusic is its own app and repository**, developed by **Starford Dev**. It is based on [LastWave for iOS](https://github.com/Clash-Projects/LastWave-iOS) by Clash Projects and remains **GPL-3.0** — full credit in [Credits](#-credits--license).

## ✨ Why FluxMusic?

Most players make you choose: quality *or* lyrics, downloads *or* discovery, beautiful *or* powerful. FluxMusic refuses the trade-off.

| | |
|---|---|
| 🎧 **Real quality** | Lossless & Hi-Res through addons, with a quality passport that shows exactly what you're hearing — never a fake badge. |
| 🎤 **Lyrics that move** | Word-by-word synced lyrics blended into the player, plus translation, romanization and shareable lyric cards. |
| 🌊 **Flow, not gaps** | Automix, crossfade, Smart Arrange and Infinite Radio keep the music moving. |
| 🏆 **Your year in music** | A full-screen, music-playing Wrapped story, listening stats, streaks and a sonic fingerprint. |
| 🪟 **Liquid Glass** | A modern Apple Music-inspired interface, curated colour themes and liquid-glass app icons in every colour. |

---

## 🚀 Features

<table>
<tr>
<td width="50%" valign="top">

### ▶️ Playback
- Songs, videos & podcasts from YouTube Music
- Background playback, Lock Screen & Dynamic Island
- **Automix** & crossfade with live BPM view
- Smart Arrange queue ordering
- Infinite Radio & song recognition (**Name a Song**)
- Sleep timer, tempo & pitch controls
- Siri shortcuts & Live Activities

### 🎚️ Audio
- **Lossless / Hi-Res via addons** (incl. Tidal)
- Automatic quality fallback ladder
- **Quality Passport** — codec, bitrate, source
- 10-band + **parametric EQ**
- **AutoEQ** headphone profiles
- Loudness normalization, karaoke vocal-cut, spatial widening

</td>
<td width="50%" valign="top">

### 🎤 Lyrics
- Word-by-word synced lyrics in the player
- Multiple providers, your choice of order
- Translation & romanization, together or solo
- Lyric styles, fonts & alignment
- **Lyric cards** — share lines as artwork
- Enhanced LRC saved with downloads

### 📚 Library & Discovery
- YouTube Music sync: likes, playlists, history
- Spotify recommendations & playlist import
- Apple Music / YouTube / CSV / M3U import
- Local music files & folder sync
- Downloads with artwork, Canvas & lyrics
- 2 GB play cache for offline replays

</td>
</tr>
<tr>
<td width="50%" valign="top">

### 🏆 Stats & Wrapped
- Extravagant **Wrapped** story with music
- Top songs, artists, albums & minutes
- Listening heatmap, clock & streak garden
- Sonic Fingerprint, Time Machine, Song DNA
- Last.fm scrobbling
- **Jam** — listen together with friends

</td>
<td width="50%" valign="top">

### 🎨 Interface
- Apple Music-inspired Home, Explore, Radio, Library
- Frameless Canvas player — artwork fills the screen
- Curated colour themes, easy switching
- **Liquid-glass app icons** — emerald, amber, red, blue, purple, orange, pink, teal, black & white
- Home Screen widgets
- Profile with badges, streaks & share card

</td>
</tr>
</table>

---

## 📲 Install

FluxMusic is distributed as an **unsigned IPA** — there is no App Store release.

1. Download **`FluxMusic-<version>.ipa`** from [Releases](https://github.com/leonfeeney1/FluxMusic-iOS/releases/latest).
2. Sign & install it with **ESign** (enable **merge entitlements**), **SideStore**, **AltStore**, or your preferred signing tool.
3. Open FluxMusic and press play — **no account needed**.
4. *(Optional)* In **Settings**, add your addons for Lossless/Hi-Res, connect YouTube Music or Spotify, and pick your headphone profile.

> **Requirements:** iPhone or iPad on **iOS 17 or later**.
>
> **Coming from LastWave?** FluxMusic installs as a fresh app beside it. Use **Settings → Backup** in the old app, then **Restore** in FluxMusic to bring your library and settings across.

### 🔌 Addons & Tidal

FluxMusic supports BitChord/LastWave-style addons (`/manifest.json`, `/search`, `/stream`, `/mpd`). Paste an addon URL in **Settings → Addons** and FluxMusic will prefer it for playback — for example a **Tidal addon** for true Lossless and Hi-Res FLAC, with automatic fallback to YouTube quality when a track isn't available. The in-app **Addon Health** screen checks manifest, latency and last error, and **Upgrade to Lossless** can swap a playing song to the lossless source without losing your place.

---

## 🛠️ Build from Source

You need a Mac with **Xcode 26** and [XcodeGen](https://github.com/yonaskolb/XcodeGen). No third-party Swift packages.

```bash
git clone https://github.com/leonfeeney1/FluxMusic-iOS.git
cd FluxMusic-iOS
xcodegen generate
open LastWave.xcodeproj
```

<details>
<summary><strong>CI builds (Codemagic)</strong></summary>

<br/>

Release IPAs are built on **Codemagic** (Mac mini M4) from [`codemagic.yaml`](codemagic.yaml): XcodeGen generates the project, the app is built unsigned for device, alternate liquid-glass icons and entitlements are packaged, and the IPA is verified before publishing to [Releases](https://github.com/leonfeeney1/FluxMusic-iOS/releases).

Addons that need signed requests refuse a build without the signing secret. If you have it, set `ADDON_CLIENT_SECRET` and run `python3 scripts/embed_secrets.py` before `xcodegen generate`.

</details>

<details>
<summary><strong>Project layout</strong></summary>

<br/>

- `LastWave/` — the app (internal target/module names still say LastWave; the app is FluxMusic)
- `LastWaveWidgets/` — Home Screen widgets & Live Activities
- `LastWaveTests/` — unit tests
- `docs/` — architecture notes, including [docs/native-architecture.md](docs/native-architecture.md)
- `scripts/` — IPA checks and secret embedding

</details>

---

## 🗺️ Roadmap

- [ ] CarPlay
- [ ] Discord Rich Presence
- [ ] ListenBrainz & Libre.fm scrobbling
- [ ] SponsorBlock skipping
- [ ] SMB / WebDAV / NAS streaming
- [ ] Playlist suggestions & auto-sync offline
- [ ] Multiple queues
- [ ] Player layout & widget style packs
- [ ] Screenshots & demo video in this README

*Ideas and bug reports are welcome in [Issues](https://github.com/leonfeeney1/FluxMusic-iOS/issues).*

---

## ❓ FAQ

<details>
<summary><strong>Is FluxMusic on the App Store?</strong></summary>

<br/>

No. Download the unsigned IPA from [Releases](https://github.com/leonfeeney1/FluxMusic-iOS/releases/latest) and sign it with ESign (merge entitlements), SideStore or AltStore.

</details>

<details>
<summary><strong>Do I need an account?</strong></summary>

<br/>

No — playback works without one. Connecting YouTube Music syncs your likes, playlists and history; connecting Spotify powers recommendations and imports.

</details>

<details>
<summary><strong>How do I get Lossless / Hi-Res?</strong></summary>

<br/>

Add a compatible addon (such as a Tidal addon) in **Settings → Addons**. FluxMusic prefers the addon source, shows the true format in the quality badge and Quality Passport, and falls back gracefully when lossless isn't available.

</details>

<details>
<summary><strong>Why is the icon blank / why won't alternate icons switch?</strong></summary>

<br/>

Make sure you're on the latest release and that your signing tool merges entitlements (in ESign, enable that option). Alternate icons are liquid-glass vector icons with PNG fallbacks for older iOS versions.

</details>

<details>
<summary><strong>Does it work offline?</strong></summary>

<br/>

Yes. Explicit downloads (with artwork, Canvas and lyrics) and the play cache both play offline. Cached songs can be managed in **Settings → Storage**.

</details>

<details>
<summary><strong>How do updates work?</strong></summary>

<br/>

FluxMusic checks this repo's [Releases](https://github.com/leonfeeney1/FluxMusic-iOS/releases) and can download the new IPA in-app for you to sign and install. iOS does not allow direct sideloading from inside an app, so the final install step is always yours.

</details>

---

## 🙏 Credits & License

FluxMusic is based on **[LastWave for iOS](https://github.com/Clash-Projects/LastWave-iOS)** by **Clash Projects** and its contributors, which itself builds on:

- **[LastWave-Native](https://github.com/Clash-Projects/LastWave-Native)** — the Android app LastWave is based on
- **[Metrolist](https://github.com/MetrolistGroup/Metrolist)**, **[InnerTubeX](https://github.com/MetrolistGroup/innertubex)** & **[QuackJS](https://github.com/MetrolistGroup/quackjs)** — YouTube playback
- **[AutoEQ](https://github.com/jaakkopasanen/AutoEq)** — headphone measurements
- **[LRCLIB](https://lrclib.net/)**, **[Better Lyrics](https://github.com/better-lyrics/better-lyrics)** & **[LyricsPlus](https://github.com/ibratabian17/YouLyPlus)** — synced lyrics
- Ideas adapted from **[K007-K/BitChord](https://github.com/K007-K/BitChord)** (GPL-3.0)

Licensed under **[GPL-3.0](LICENSE)**. What was adapted from where is documented in [UPSTREAM_NOTICES.md](UPSTREAM_NOTICES.md).

---

## ⚖️ Disclaimer

FluxMusic is an open-source, non-commercial application developed strictly for educational and research purposes.

- **No affiliation:** not affiliated with, funded, authorized, endorsed by, or in any way associated with Google LLC, YouTube, YouTube Music, Spotify, Apple Inc., Tidal, Last.fm, or any of their subsidiaries.
- **No hosted content:** FluxMusic does not host, store on private servers, or distribute copyrighted media. Playback streams and metadata are resolved directly from public endpoints and user-configured addons.
- **Trademarks:** all product names, logos and trademarks belong to their respective owners.

<div align="center">

<img src="https://capsule-render.vercel.app/api?type=waving&color=0:F5B829,55:10B981,100:0F4C3A&height=110&section=footer" alt="" width="100%" />

**FluxMusic** · Built by Starford Dev · *Your music, in full flow.*

</div>
