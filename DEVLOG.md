# Development Log

A running record of each session and why things were built the way they were. Plain language, oldest first.

---

## How to Read This

- **Sessions** are dated entries: what changed, what got decided, what came up.
- **Design Decisions** cover the trade-offs, meaning what else was on the table and why it lost.
- **Architecture state** is a quick snapshot of where things stand after each session.

The product decisions themselves live in `docs/design/decisions.md`. This log is about the build.

---

## Sessions

### 2026-12-01: Project setup

**What happened:**
- Started the repo. Copied the original brainstorm and its screenshots from my vault into `docs/design/`.
- Wrote down the first round of decisions in `docs/design/decisions.md`.
- Added `CLAUDE.md` with how we work, how decisions get written down, and the stack.
- Picked EGM for design docs and reviews, writing to `docs/design/`.

**Design Decisions:**

*Why SwiftData + iCloud over plain markdown files?*
Files would have let me open my notes in Obsidian, but then I'd have to handle syncing and outside edits myself. I care more about my phone just working later. An export can cover the "get my notes out" part.

*Why no reading timer?*
I'd forget to start it. Entering where I stopped when I finish an entry is enough, and time can be estimated from pages read.

*Why push comics to later?*
Issues and collected editions track progress differently than pages. Getting books right first, and keeping the data setup open to comics, is less work than designing both at once.

**Architecture state after this session:**
```
No code yet.
docs/design/brainstorm.md    original idea + screenshots
docs/design/decisions.md     decisions so far + open questions
Next: EGM design draft -> review -> editor test -> Xcode project
```

<!-- TEMPLATE: copy this block to start a new session entry

### YYYY-MM-DD: Session Title

**What happened:**
-

**Design Decisions:**

*Decision title?*
Why this choice was made.

**Architecture state after this session:**
```
Snapshot.
```

-->
