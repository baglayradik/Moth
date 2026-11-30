# Changelog

All notable changes to this project are documented in this file.
The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and the project follows [Semantic Versioning](https://semver.org/).

## [1.0.0] – 2026-11-29

### Added

- `MothCore`: logging with levels, categories and a payload: a string, `LogValue` or your own
  `LogPayload`; a string with JSON is stored as a JSON tree.
- SQLite storage (default) and in-memory storage, retention by age and size.
- Masking of headers and keys before storage (`Moth.Masking.defaultHeaders`: `authorization`,
  `cookie`, `set-cookie`), truncation of oversized fields; in JSON only the long values are cut.
- Network records: request, response, failure, duration, cURL and slow request threshold
  (a value that is not finite or not above 0 falls back to the default).
- Sinks: `OSLogSink` and custom `LogSink` receivers, per-category output settings.
- Reading API: `entries`, `count`, `clear` and `export`, `launchID` of the current launch.
- Export to HTML and JSONL.
- `LogWriter` and `LogReader` for feature modules, both implemented by `Moth`; `LogRetention` for
  retention limits: `.days(7)` or `.seconds(3_600)`, `.megabytes(50)`, `.kilobytes(512)` or
  `.bytes(500_000)`.
- `MothUI` (iOS 15+): `MothView(moth:)` for SwiftUI and `MothViewController(moth:)` for UIKit.
- `MothViewController(moth:theme:onDismiss:)` reports when the viewer is closed by Done or by
  swiping the sheet down.
- The viewer's navigation bar keeps the system look when the app styles bars through
  `UIAppearance`; buttons still use the app's tint.
- Entry details put each key above its value in a monospaced font; long values wrap anywhere
  without inserted hyphens and are copied with a long press.
- Viewer: stable list with a "↑ N new" pill, launch problems banner, search in the bottom bar,
  activity strip, Liquid Glass on iOS 26 with a material fallback on iOS 15–25.
- `MothTheme` with colors (grey screen, white cards, `success`, category colors) and fonts
  (`subheadline`).
- Localization: English and Russian, the viewer and the HTML export follow the app language.
- HTML export shows a summary without JavaScript, for example in the iOS Files preview.
- `Moth.Configuration.timeZone`: any `TimeZone` for the viewer and the HTML export, the device one
  by default.
- Retention and time zone chosen by testers in the viewer settings over the configured ones:
  "Storage" and "Display" cards, the time zone menu offers the configured, the system and UTC
  zones.
- Viewer rows and the entry header show a "Warning" or "Error" badge under the time, network
  entries included.
- Entry body is shown in full JSON syntax with collapsible objects and arrays; "Copy" sits in the
  card header.
- DocC documentation for `MothCore` and `MothUI` with articles in English and Russian, built by
  Swift Package Index.
