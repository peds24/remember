<div align="center">

# Remember

**A quiet place to keep track of what's happening in the books you're reading.**

[![License: GPL v3](https://img.shields.io/badge/license-GPLv3-blue.svg)](LICENSE)
![Platform: macOS](https://img.shields.io/badge/platform-macOS-lightgrey.svg)
![Status: early design](https://img.shields.io/badge/status-early%20design-orange.svg)

</div>

---

I kept forgetting what happened between reading sessions, especially with comics. Remember is my fix for that: a small Mac app where you write a quick note after you read, log where you stopped, and get caught up the next time you pick the book back up.

It only tracks what you're reading right now. No backlog, no shelves, no social feed.

## What it does

- **Command bar first.** The app opens to a small Spotlight-style bar.
  - `add <title or ISBN>` finds the book and pulls in its details
  - `write <book>` starts a new entry
  - `remember <book>` shows your latest entry, and you can flip back through older ones
  - `finish <book>` marks it done and opens a review with a rating out of 5
- **Writing that stays out of the way.** A focus mode like Bear or Ulysses, set in Literata. Markdown formats as you type and the symbols stay hidden. New entries show faded prompts that disappear when you start writing.
- **Book stats instead of word counts.** Progress, pages or chapters left, when you started, and a rough reading time, all worked out from where you say you stopped.
- **Light and dark themes.**
- **Everything stays on your Mac.** No account, no cloud.

Books come first. Comics support (issues, collected editions) is planned.

## Install

Not ready yet. When it is, it'll install through Homebrew:

```sh
brew install --cask peds24/tap/remember
```

## Building from source

Coming once the Xcode project exists. You'll need a Mac running macOS 15 or later and Xcode.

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
