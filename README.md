<p align="center">
  <img src="assets/logo/search_logo.png" alt="Simsek Torrent logo" width="180">
</p>

<h1 align="center">Simsek Torrent</h1>

<p align="center">
  A torrent client, multi-part download manager and web browser in one Windows application.
</p>

<p align="center">
  <img src="https://img.shields.io/badge/version-0.1%20Beta-orange" alt="Version 0.1 Beta">
  <img src="https://img.shields.io/badge/platform-Windows-blue" alt="Platform: Windows">
  <img src="https://img.shields.io/badge/built%20with-Flutter-02569B" alt="Built with Flutter">
</p>

---

## Overview

Simsek Torrent brings BitTorrent downloads and multi-part HTTP downloads, similar to traditional download managers, into a single interface. A built-in WebView2 browser lets you find files and send them to the download manager without switching applications.

> **Beta notice:** version 0.1 is an early release. Features and behaviour may change, and some limitations are listed below.

## Table of contents

- [Features](#features)
- [How it works](#how-it-works)
- [Tech stack](#tech-stack)
- [Requirements](#requirements)
- [Getting started](#getting-started)
- [Usage](#usage)
- [Configuration](#configuration)
- [Project structure](#project-structure)
- [The patched WebView2 plugin](#the-patched-webview2-plugin)
- [Known limitations](#known-limitations)
- [Troubleshooting](#troubleshooting)
- [Versioning and changelog](#versioning-and-changelog)
- [Disclaimer](#disclaimer)

---

## Features

### Torrent downloads
- Add magnet links or `.torrent` files
- Drag and drop `.torrent` files onto the window
- Pause, resume and remove torrents
- Live progress, speed and size
- Configurable connection limit and sequential download
- The torrent list is saved locally; magnet downloads are re-added on startup

### HTTP / HTTPS downloads
- Multi-part downloading (1–16 connections, 8 by default) when the server supports range requests
- Automatic fallback to a single connection
- Pause and resume during the current session
- Never overwrites an existing file: `file.zip` becomes `file (1).zip`
- Incomplete downloads are detected and reported as errors

### Built-in browser
- Powered by Microsoft Edge WebView2
- Custom start page with the Simsek logo and search box
- Google, Bing, DuckDuckGo, Yandex and Baidu search
- A confirmation dialog before a file is downloaded
- **Find Files**: scans the current page for downloadable files
- Pop-ups can open in the same window

### Desktop experience
- Custom title bar
- System tray integration
- Localized interface
- Quick access to the download folder

---

## How it works

**Torrents.** `TorrentService` runs a `libtorrent` session, polls each torrent once per second and saves the list locally.

**HTTP downloads.** `HttpDownloadService` first checks the file size and range support. If possible, it splits the file into parts, downloads them in parallel and merges them after verifying the total size. Otherwise it uses one connection.

**Browser.** When a page starts an `http(s)` download, the plugin cancels the WebView2 transfer and the app asks for confirmation before its own download manager takes over.

---

## Tech stack

| Purpose | Package |
|---|---|
| UI framework | Flutter (Windows desktop) |
| Torrent engine | `libtorrent_dart` |
| Embedded browser | `webview_windows` (local, patched copy) |
| Local storage | `hive_flutter` |
| Window management | `window_manager` |
| System tray | `system_tray` |
| File picking and drag & drop | `file_picker`, `desktop_drop` |
| Localization | `easy_localization` |

---

## Requirements

- Windows 10 or 11 (64-bit)
- Flutter 3.27 or newer
- Visual Studio 2022 with the **Desktop development with C++** workload
- [WebView2 Runtime](https://developer.microsoft.com/microsoft-edge/webview2/)
- Git

---

## Getting started

```bash
git clone <your-repository-url>
cd simsek_torrent
flutter pub get
flutter run -d windows
```

Release build:

```bash
flutter build windows --release
```

The output is in `build\windows\x64\runner\Release\`. Distribute the whole folder, not only the `.exe`.

---

## Usage

**Add a download**: open the **Downloads** tab, press **+** and paste a `magnet:`, `http://` or `https://` link.

**Open a torrent file**: drag it onto the window, or use the torrent file button on the empty Torrent list.

**Download from the browser**: open the **Browser** tab, visit a page and click a download link. Confirm in the dialog, then follow progress under **Downloads → HTTP**.

---

## Configuration

Settings are stored in the Hive `settings_box`.

| Key | Description | Default |
|---|---|---|
| `download_path` | Download folder | `%USERPROFILE%\Downloads\SimsekTorrent` |
| `http_max_parts` | Connections per HTTP download | `8` |
| `max_connections` | Connections per torrent | `50` |
| `sequential_download` | Download torrent pieces in order | `false` |
| `search_engine` | Browser search engine | `google` |
| `block_popups` | Open pop-ups in the same window | `true` |

---

## Project structure

```
lib/
├── models/      torrent_model.dart
├── screens/     home, browser and settings screens
├── services/    torrent_service.dart, http_download_service.dart
├── theme/       app_theme.dart
└── widgets/     title bar, download cards and dialogs
assets/logo/     application logo
packages/
└── webview_windows/   patched WebView2 plugin
```

---

## The patched WebView2 plugin

The copy in `packages/webview_windows` cancels WebView2's own `http(s)` downloads and reports them to the app, which shows its download dialog. Downloads from `blob:` and `data:` addresses are still handled by WebView2. Keep this change if you update the plugin.

---

## Known limitations

- Downloads started from the dialog do not share browser cookies, so login-protected or one-time links may fail.
- The HTTP download list is not kept after the app is closed.
- Torrents added from `.torrent` files are not resumed after a restart.
- Upload and download speed limits are not applied yet.

---

## Troubleshooting

**Error C1041 (cannot open program database)**: close the app (including the tray icon) and your IDE, then run:

```bash
flutter clean
flutter pub get
flutter run -d windows
```

**Blank browser tab**: make sure the WebView2 Runtime is installed.

---

## Versioning and changelog

Current version: **0.1 Beta**.

All releases and their changes are documented in [CHANGELOG.md](CHANGELOG.md).

---

## Disclaimer

Use this software only to download content you have the right to access. You are responsible for complying with the laws of your country.