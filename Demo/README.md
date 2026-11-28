# Moth Demo

Demo app for the Moth logging library. It shows `MothView` in a sheet over a journal with about 40
seeded entries: network requests (200, 404, 500, no response, a slow login), logs in several
categories and masked values (`password`, `phone`, `token` keys and the `Authorization` header).
A new entry is logged every 3 seconds. The switch on the start screen applies a custom theme with a
yellow accent, which shows host theming.

## Run

1. Open `Demo/MothDemo.xcodeproj` in Xcode 16 or newer.
2. Pick the `MothDemo` scheme and an iOS 15+ simulator.
3. Press Run. The project uses the local package (`..`), so no signing or setup is needed.
