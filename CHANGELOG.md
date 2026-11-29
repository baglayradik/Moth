# Changelog

All notable changes to this project are documented in this file.
The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and the project follows [Semantic Versioning](https://semver.org/).

## [1.0.0] – Unreleased

### Added

- `MothCore`: logging with levels, categories, metadata and typed `LogPayload` attachments.
- SQLite storage (default) and in-memory storage, retention by age and size.
- Masking of headers and keys before storage (`Moth.Masking.defaultHeaders`: `authorization`,
  `cookie`, `set-cookie`), truncation of oversized fields.
- Network records: request, response, failure, duration, cURL and slow request threshold
  (a value that is not finite or not above 0 falls back to the default).
- Sinks: `OSLogSink` and custom `LogSink` receivers, per-category output settings.
- Reading API: `entries`, `page`, `count`, `clear`, `summary(bucketCount:)`, `launches` and the
  `changes` stream (a slow subscriber keeps the newest 100 events).
- `LogLaunch.appVersion` and `build` are `nil` when Info.plist has no value.
- Export to HTML and JSONL.
- `LogWriter` for feature modules and `LogStore` for the viewer, both implemented by `Moth`;
  `LogRetention` for retention limits.
- `MothUI` (iOS 15+): `MothView(store:)` for SwiftUI and `MothViewController(store:)` for UIKit.
- Viewer: stable list with a "↑ N new" pill, launch problems banner, search in the bottom bar,
  activity strip, Liquid Glass on iOS 26 with a material fallback on iOS 15–25.
- `MothTheme` with colors (grey screen, white cards, `success`, category colours) and fonts
  (`subheadline`).
- Localization: English and Russian, the viewer and the HTML export follow the app language.
- HTML export shows a summary without JavaScript, for example in the iOS Files preview.
- `Moth.Configuration.timeZone`: any `TimeZone` for the viewer and the HTML export, the device one
  by default.
- Retention and time zone chosen on the device over the configured ones: `setRetention`,
  `storageSize`, `setTimeZone`. The viewer settings have "Storage" and "Display" cards, the time
  zone menu offers the configured, the system and UTC zones.
