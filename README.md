# WhenBar

A lightweight native macOS menu bar app for instant timezone conversions without ever having to think about Daylight Saving Time.

![WhenBar — Instant natural-language timezone conversion and 24-hour overlap scrubber](assets/screenshot.png)

## Why WhenBar?

If you live somewhere without Daylight Saving Time and frequently take calls across New Zealand, the US, Europe, and Australia, checking `"Does 3pm NZST work?"` shouldn't require opening a browser tab or memorizing whether someone is currently on `PST` vs `PDT` or `NZST` vs `NZDT`.

Hit **`⌥⌘T`** (Option + Command + T) from anywhere, type or paste a time, glance at your local time, and hit **Enter** to copy a reply snippet.

## Features

- **Natural-language input & email paste** — type casual phrases or paste straight from an email or Slack message:
  - `3pm nz` · `9:30am sf` · `14:00 london`
  - `Thursday at 3:30 PM NZDT` · `tomorrow 10am uk` · `dec 15 4pm nz`
  - `2-3:30pm nz` · `11-1pm est` (time ranges)
  - `10am to nz` · `9am sf to london` (explicit direction, plus 1-click **Swap**)
  - `in 3 hours` · `3pm utc+13` · `nz` (current time lookup)
- **Zero-headache Daylight Saving Time** — every city and abbreviation anchors to its real IANA timezone. If someone writes `3pm nzst` in December (when Auckland is on `NZDT`, UTC+13) or `9am pst` in July (when San Francisco is on `PDT`, UTC-7), WhenBar automatically adjusts to their actual local time and shows a plain-English note (with a 1-click toggle if they truly meant a fixed offset). Pinned cities also warn you when clocks change within the next 14 days.
- **Interactive 24-hour work-hours overlap strips** — each pinned city displays a 24-hour bar aligned to *your* day (`green` = their 9–6 work hours, `orange` = early/evening, `indigo` = night). Click or drag directly on any strip—or use the slider and date stepper—to line up humane call times across regions.
- **Custom nicknames** — right-click any pinned city to nickname it after a person or team (e.g. `"Alex"` or `"London Team"`) so you can type `3pm alex` directly in the quick bar.
- **One-click copy** — copies clean scheduling text like `10:00 AM SGT (3:00 PM NZDT)` or a multi-city summary.
- **Native & tiny** — pure Swift + SwiftUI + AppKit, zero external dependencies, optional menu bar clock peek, global `⌥⌘T` hotkey (no Accessibility permission required), and optional **Launch at Login**.

## Install from Source

Requires **macOS 14+** and Swift 6+ (`xcode-select --install` is enough — full Xcode is not required).

```bash
git clone https://github.com/agrimsingh/whenbar.git
cd whenbar
./scripts/build-app.sh
open ~/Applications/WhenBar.app
```

`scripts/build-app.sh` compiles the release binary, generates the app icon, bundles and ad-hoc signs `~/Applications/WhenBar.app`.

## Run Tests

```bash
swift run WhenBarSelfTest
```

## License

[MIT](LICENSE)
