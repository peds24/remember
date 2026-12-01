# Remember

A Mac app for keeping notes on what I'm currently reading, so I remember what happened between sessions. See `docs/design/brainstorm.md` for the original idea and `docs/design/decisions.md` for every call made so far.

EGM artifact directory: docs/design/

## How we work
- Pedro makes the product and design decisions. Claude writes the code.
- Don't change or work around a decision in `docs/design/decisions.md` without asking first. If something open needs a call, bring it to Pedro.
- Design goes through EGM (`/egm:egm-draft`, `/egm:egm-review`) and gets approved before it's built.

## Documenting decisions
- Every decision Pedro makes goes into `docs/design/decisions.md` in the same session, under a dated heading.
- Write it in Pedro's voice: first person, plain and casual, short sentences, like he wrote it himself. No AI-sounding filler or buzzwords ("seamless", "robust", "leverage", "elevate"), no em dashes, no marketing tone.
- Don't delete old decisions. Cross them out (`~~old~~`) and add the new call with its date.
- Keep the "Still open" list current.
- Log each coding session in `DEVLOG.md` (same plain style).

## Stack
- SwiftUI, macOS first (target macOS 15+). iOS later, so keep models and logic out of view code.
- SwiftData, local only for now (no iCloud, no paid Apple account). Keep models CloudKit-compatible so sync can be turned on later.
- Book info: Open Library, falling back to Google Books.
- License: GPL-3.0. Repo: github.com/peds24/remember. Ships as a Homebrew cask from `peds24/tap`.
- Public repo: README, CONTRIBUTING, and issue/PR templates are user-facing. Keep them plain and in Pedro's voice too.
- v1 is books only. Comics come later, so don't hardcode "pages" in a way that blocks issue-based progress.
