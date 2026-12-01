# Decisions

My running list of calls I've made on Remember. Newest at the bottom. If something here changes, I cross it out and add the new call with a date instead of deleting the old one.

Still open stuff is at the end.

---

## 2026-12-01

### What this app is for
I can't remember what happened between reading sessions, especially with comics. I want a place to jot down notes after I read so I can pick back up. It only tracks what I'm reading right now. No backlog, no want-to-read list.

### Mac first, built in SwiftUI
I want it to feel like Bear or Ulysses, so it should be a real Mac app. SwiftUI gets me that, and most of the code should carry over when I do the iPhone version later. I'm fine with it being Apple only.

### Data lives in the app (SwiftData + iCloud)
I'm keeping entries in the app's own database and syncing through iCloud. I thought about saving plain .md files so I could open them in Obsidian, but I'd rather have sync to my phone just work. If I want my notes out later, I'll add an export.

### Progress is something I enter myself
When I finish writing an entry, I put down where I stopped, either a page number or a chapter. That's it. The app does the math from there.

### Stats come from progress + the book's info
Since the book info gets pulled in when I add it, the app can work out:
- % done
- pages or chapters left
- how long since I started (from the day I added it)
- a rough reading time, based on how many pages I read between entries

I'm not running a timer. The reading time is an estimate and should say so.

### Book info from Open Library, Google Books as backup
Both are free and don't need a key. `add` searches by title or ISBN.

### Comics wait
Comics need their own logic. Single issues move forward differently than pages, and collected editions bundle a bunch of issues together. v1 is books only, but I don't want the data setup to box me out of adding comics later.

### Command bar first
The app opens to a small Spotlight/Raycast-style bar. Commands:
- `write [book]` starts a new entry
- `remember [book]` shows my latest entry, with back/forward to older ones and a button to start a new one
- `add [title or ISBN]` looks the book up and asks if I want to write an entry
- `finish [book]` marks it done and opens a review entry with a rating out of 5

### Writing should feel like Bear's focus mode
Literata font. Markdown formatting shows up as I type but the symbols stay hidden. A new entry shows some faded prompt text that goes away when I start typing. If I hit Tab, the prompt stays and I write under it.

### Layout
Binder-style tabs for each book, and a sidebar that goes book → entries, kind of like Notability or OneNote. Where Ulysses shows word count, I want book stats: progress, what's left, and when I started.

### Themes
One light theme and one dark theme to start. Light is based on Bear's "High Contrast" (white, dark text, blue accent). Dark is based on Bear's "Dark Notes" (near-black, light text, orange-yellow accent). Screenshots are in `attachments/`.

### How I'm working on this
I make the calls, Claude writes the code. Design goes through EGM docs in `docs/design/` first, and I approve them before anything gets built.

### Open source under GPL-3.0
I want people to be able to help, but I don't want someone taking it and turning it into their own closed, paid app. GPL lets anyone use it, change it, and contribute. But if they ship a modified version, it has to stay open too. I looked at MIT, but that lets anyone take it closed and sell it. A noncommercial license would have been stricter, but it isn't real open source, and contributors tend to stay away from those.

The name "Remember" and the icon aren't covered by the license. If someone forks it, they need their own name.

### Install through Homebrew
It'll be a cask in my own tap (`peds24/tap`), so `brew install --cask peds24/tap/remember`. Code is on GitHub at peds24/remember.

---

## Still open

- **Chapters.** The book APIs give page counts but not chapter counts. My plan is to have `add` ask how many chapters there are, and I can skip it. Chapter stats only show up if I fill it in.
- **Reading pace.** For the time estimate, I'm thinking about 1.5 min per page that I can change in settings. Need to confirm.
- **The editor.** Hiding the markdown symbols while I type is the hardest part to build. Do a quick throwaway test of just the editor before building the rest around it.
- **Prompt text.** What the faded prompts actually say for a normal entry vs. a finish/review entry.
- **Exact theme colors.** Pull them from the screenshots when we get to the look.
- **Signing.** For a smooth brew install the app needs to be signed and notarized by Apple. That means a paid Apple Developer account ($99/yr). Without it, macOS blocks the app on first open. Decide before the first release.
