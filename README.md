<div align="center">

# Remember

**A quiet place to keep track of what's happening in the books you're reading.**

[![License: GPL v3](https://img.shields.io/badge/license-GPLv3-blue.svg)](LICENSE)
![Platform: macOS](https://img.shields.io/badge/platform-macOS-lightgrey.svg)
![Status: in development](https://img.shields.io/badge/status-in%20development-yellow.svg)

</div>

---

I kept forgetting what happened between reading sessions, especially with comics. Remember is my fix for that: a small Mac app where you write a quick note after you read, log where you stopped, and get caught up the next time you pick the book back up.

It only tracks what you're reading right now. No backlog, no shelves, no social feed.

## What it does

- **Where you left off.** With nothing open, the window lists what I'm reading: my last line, where I stopped, and one button to keep going. The command bar shows the same list before I type.
- **Command bar first.** The app opens to a small Spotlight-style bar.
  - `add <title or ISBN>` finds the book and pulls in its details
  - `write <book>` starts a new entry
  - `remember <book>` shows your latest entry, and you can flip back through older ones
  - `finish <book>` marks it done and opens a review with a rating out of 5
  - `mark <book> <page>` logs where you stopped without writing anything
- **Add from the window too.** "＋ Add" at the bottom of the sidebar (or ⌘N) opens a search. The camera button next to it reads a book's or a comic's barcode, so if I'm holding it I don't have to type anything.
- **Writing that stays out of the way.** Notes are plain markdown, set in Literata. New entries show faded prompts that disappear when you start writing. Formatting as you type, with the symbols hidden like Bear or Ulysses, comes with the editor work.
- **Book stats instead of word counts.** Progress, pages or chapters left, when you started, and a rough reading time, all worked out from where you say you stopped.
- **Light and dark themes.**
- **Everything stays on your Mac.** No account, no cloud.

## Comics

I read a lot of comics, so they get their own handling.

- **Single issues** come in by barcode through [Metron](https://metron.cloud), typed or scanned with the camera. Metron needs a free account. A scan reads the small add-on code too, and I confirm the issue before it's added.
- **Collected editions** (trades, omnibuses) are just books, found by ISBN like anything else.
- **Series** get one tab for the whole run. I log each issue I read, and Remember tells me when the next one is out.
- **Marks** are for when I read without writing anything: `mark absolute batman #15` and it's logged.
- **Trades** found by ISBN also check the [Grand Comics Database](https://www.comics.org), which knows comic collections that book databases often don't, including what issues they collect. Comic details from the Grand Comics Database (comics.org), under CC BY-SA 4.0.

### Setup

Open Settings → Accounts and add your Metron username and password. You can also add a Google Books API key there, which is optional and only helps when Open Library comes up empty. Both are kept in your Mac's keychain, never in a file.

## Install

Not ready yet. When it is, it'll install through Homebrew:

```sh
brew install --cask peds24/tap/remember
```

## Building from source

You'll need a Mac running macOS 15 or later and Xcode 27 or later. The Xcode project is generated from `project.yml`, so it isn't in the repo.

```sh
brew install xcodegen
xcodegen generate
```

Then open `Remember.xcodeproj` in Xcode and run it, or build from the terminal:

```sh
xcodebuild -project Remember.xcodeproj -scheme Remember build
```

**First open.** The app isn't signed with a paid Apple account, so macOS will block it the first time. Go to System Settings → Privacy & Security and click "Open Anyway".

**Hotkey.** ⌃⌥R opens the command bar from any app. You can change it in Settings.

**Your data.** Everything lives in `~/Library/Application Support/Remember/`, which Time Machine backs up.

## How it's being built

Everything starts as a written decision before any code gets written.

- [`docs/design/decisions.md`](docs/design/decisions.md) has every call made so far and what's still open
- [`docs/design/brainstorm.md`](docs/design/brainstorm.md) is the original idea
- [`docs/design/v1-core.md`](docs/design/v1-core.md) is the design for the first version
- [`docs/design/editor.md`](docs/design/editor.md) is the design for the writing editor
- [`DEVLOG.md`](DEVLOG.md) is the session-by-session build log

## Contributing

Ideas, bug reports, and pull requests are welcome. Read [CONTRIBUTING.md](CONTRIBUTING.md) first. The short version: open an issue before starting anything big so we can agree on it.

## License

Remember is free software under the [GNU General Public License v3.0](LICENSE). You can use, study, change, and share it. If you distribute a modified version, it has to stay open under the same license.

The name "Remember" and the app icon are not covered by the license. If you fork it and ship your own version, please give it a different name and icon.

© 2026 Pedro Serdio
