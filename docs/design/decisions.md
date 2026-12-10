# Decisions

My running list of calls I've made on Remember. Newest at the bottom. If something here changes, I cross it out and add the new call with a date instead of deleting the old one.

Still open stuff is at the end.

---

## 2026-12-01

### What this app is for
I can't remember what happened between reading sessions, especially with comics. I want a place to jot down notes after I read so I can pick back up. It only tracks what I'm reading right now. No backlog, no want-to-read list.

### Mac first, built in SwiftUI
I want it to feel like Bear or Ulysses, so it should be a real Mac app. SwiftUI gets me that, and most of the code should carry over when I do the iPhone version later. I'm fine with it being Apple only.

### Data lives in the app (SwiftData ~~+ iCloud~~)
I'm keeping entries in the app's own database ~~and syncing through iCloud~~ (no iCloud for now, see 2026-12-01 below, "Everything stays local"). I thought about saving plain .md files so I could open them in Obsidian, but I'd rather have sync to my phone just work. If I want my notes out later, I'll add an export.

### Progress is something I enter myself
When I finish writing an entry, I put down where I stopped, ~~either a page number or a chapter~~ in whatever unit that book uses (see 2026-12-01 below, "Pages or chapters is set per book"). That's it. The app does the math from there.

### Stats come from progress + the book's info
Since the book info gets pulled in when I add it, the app can work out:
- % done
- pages or chapters left
- how long since I started (from the day I added it)
- a rough reading time, based on how many pages I read between entries

I'm not running a timer. The reading time is an estimate and should say so.

### Book info from Open Library, Google Books as backup
Both are free and don't need a key. `add` searches by title or ISBN.

### ~~Comics wait~~
~~Comics need their own logic. Single issues move forward differently than pages, and collected editions bundle a bunch of issues together. v1 is books only, but I don't want the data setup to box me out of adding comics later.~~ Changed 2026-12-04: comics go in v1 (see "Comics are in v1").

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

### The editor gets its own design doc
The first design doc covers the core: data, the command bar, book lookup, navigation, stats, sync, and themes. The editor that hides the markdown is the riskiest part, so it gets its own design after the throwaway test. Until then the core just uses a plain text box, and entries are saved as markdown either way.

### The command bar works from anywhere
I want it to actually feel like Spotlight or Raycast. A hotkey pops the bar up over whatever app I'm in, so I can jot something down right after reading without switching to Remember first. That means the app keeps running in the background, and none of the panel code carries over to iOS. I'm fine with both.

### Where I stopped is two plain fields
Each entry stores a unit (page, chapter, and later issue) and a number. It's the simplest thing for iCloud to sync, and an older version of the app can just skip a unit it doesn't know. ~~When comics come, collected editions will need one more optional field for the volume. That's fine.~~ Changed 2026-12-04: collected editions are read by pages like a book, so no volume field (see "A collected edition is its own tab").

### Pages or chapters is set per book
~~Each entry could be a page or a chapter.~~ When I add a book I pick if I'm tracking it by pages (the default) or chapters, and every entry for that book uses that. If I mixed them, the stats would break: you can't get % done from a chapter without a chapter count, and the reading time estimate only works with pages. Chapter books just don't get a reading time estimate.

### Everything stays local, no $99 account
I'm not paying $99 a year to Apple just to get iCloud sync. Everything stays in a local database on my Mac. It still installs through my brew tap, just not notarized, so the first time it opens macOS makes you approve it in System Settings. I'm fine with that.

I looked at saving plain .md files again, since putting the folder in iCloud Drive would sync for free. Still no. It's a big rewrite, and I'd have to deal with outside edits and iCloud's duplicate files. I also skipped having the app write .md copies of entries, because edits to those copies would just get overwritten.

The data is still set up so I can turn iCloud on later without moving anything, if I ever pay for the account (the iPhone app would need it anyway). Until then my Mac is the only copy, so Time Machine is the backup. Export would help here.

### The hotkey can be changed
There's a Settings window where I can record my own shortcut for the command bar. It uses the KeyboardShortcuts package (MIT, so it's fine with GPL) instead of building the recorder myself. ~~Default is ⌃⌥Space so it doesn't fight Spotlight (⌘Space) or Raycast (⌥Space).~~ Default changed to ⌃⌥R, see below.

### Dock icon and menu bar icon
It's a normal app with a Dock icon while it's running, plus a small menu bar icon with Open Remember, Settings, and Quit. Closing the window doesn't quit it, so the hotkey keeps working. I didn't go menu-bar-only because the window is where I write, and I don't want to lose it behind other stuff.

### I can add a book by hand
If `add` doesn't find the book, or none of the results are right, there's an "Add by hand" option. Title is the only thing I have to fill in. Author, page count, and pages vs chapters are there too. No cover for those. Launch at login is a switch in Settings, off by default.

### Every session entry needs a stopping point
I have to say where I stopped before I can leave a session entry. Otherwise I'll forget, and the stats go stale. Review entries from `finish` don't need one. If I opened an entry and didn't write anything, it just gets thrown away without asking.

### Finished books stay, and I can reread
Finished books go in a "Finished" section in the sidebar, and I can still open their entries. If I want to read one again, there's a "Read again" button (and `add` offers it if I search for a book I already finished). Each time through a book is its own "reading" with its own start date, stats, and rating, so a reread starts from zero but the old notes are still there.

### Opening the app shows the bar, not the window
Still sticking with command bar first. When I open Remember from the Dock or Finder, I get the bar. The window shows up when a command needs it, or from "Open Remember" in the menu bar icon. Clicking the Dock icon when no window is open brings the bar back up.

### Clicking a book's tab shows all its entries
Clicking a binder tab opens an overview of that book: every entry with its date and first line, the stats, and a "New entry" button (or "Read again" if it's finished). That's what I had in the brainstorm. `remember` still jumps straight to the newest entry, so that's the fast way back in.

### No sandbox for now
Since I'm not paying for the Apple account, every build gets signed with a throwaway identity. A sandboxed app's data folder is tied to whichever build made it, so a brew update could get locked out of my notes, and that's the only copy. The sandbox is only required for the App Store anyway, so v1 skips it. Data goes in `~/Library/Application Support/Remember/`. If I ever go to the App Store or pay for the account, I'll move the data then.

### I can fix a book's info
Open Library's page count is an average across editions, so it'll be wrong for my copy sometimes. Each book gets an "Edit book" option for title, author, page count, and chapter count. Pages vs chapters can only change before I've logged any progress. If I type a page that's higher than the total, it offers to bump the total instead of blocking me.

### Undo finish, stop reading, and delete
If I `finish` the wrong book, I can undo it. If I give up on a book, "Stop reading" ends it without a review and it goes under Finished marked "Stopped". I can delete a book or an entry, and both ask first.

### Logging in shouldn't pop anything up
If launch at login is on, the app starts hidden. Just the hotkey and the menu bar icon. The bar only shows when I open the app myself.

### Logging out doesn't get blocked
Small exception to "every session entry needs a stopping point": if I'm logging out or shutting down, the app doesn't hold that up. The entry gets flagged and asks me next time I open it. Quitting the app myself still asks.

### Xcode project comes from XcodeGen
The Xcode project gets generated from a `project.yml` file with XcodeGen instead of being made by hand in Xcode. Claude can read and write a short text file, but not Xcode's project file. The generated project doesn't get committed. Anyone building it runs `xcodegen generate` first.

### Screens watch the database
The sidebar, tabs, and book screens read straight from the database (`@Query`), so they update on their own when I add or finish a book from the command bar. `Library` is still the only thing that changes data.

### The "where did you stop" logic lives in RememberKit
The part that decides if I can leave an entry, and what happens after I answer the sheet, moves into RememberKit. That way it gets real tests instead of me clicking around to check it, and the iPhone app gets it for free.

### Adding a book happens in the main window
`add <title>` in the command bar hands off to the main window, and the search, results, and questions happen there. The bar stays just a text box with suggestions. It hides when I click away, so a flow with several steps in it would get lost. I add books way less often than I write, so this is fine.

### Default hotkey is ⌃⌥R
⌃⌥Space turned out to be macOS's own "next input source" shortcut, so on a Mac with more than one keyboard language it wouldn't work. ⌃⌥R instead, R for Remember. I can still change it in Settings.

### If my notes won't open, tell me and let me find the file
If the database is broken or an update can't read it, the app shows an alert with where the file is, a "Show in Finder" button so I can restore it from Time Machine, and Quit. It never deletes it or starts over with an empty one.

### The "where did you stop" sheet has a Cancel
Save, Delete entry, or Cancel. Cancel keeps me on the entry and drops whatever I was trying to do. If I was quitting, it cancels the quit, same as any Mac app. I still can't actually leave the entry without answering.


## 2026-12-02

### Editor test: it works, show symbols at the cursor
Tried the throwaway editor (native Mac text view, branch `spike/editor`). It feels good. The markdown symbols stay hidden, except while my cursor is inside the bold word or link or whatever, then they show up faded so I can see what I'm editing. That's the default.

### Keep a way to see the raw markdown
There should be a button that shows the plain markdown underneath, like the "Show markdown" toggle in the test.

### Tighter text
The first try felt too big and spread out. Smaller text (15 pt Literata), less space between lines, smaller headings, and blank lines between paragraphs barely add any space.

### The editor only formats five things
Headings, bold, italic, quotes, and lists. That's what reading notes actually use. Links, code, and strikethrough just show as plain text with their symbols. Fewer things to get wrong.

### The editor uses its own simple markdown rules
No markdown library. Each paragraph gets checked on its own (heading, quote, list) and then for bold and italic inside it, like the test did. That keeps RememberKit free of dependencies and makes it easy to only redo the paragraph I'm typing in. It won't match GitHub on weird edge cases, and I'm fine with that.

### "Show markdown" shows every symbol in place
The show markdown button doesn't open a side pane like in the test. It makes the same editor show all the symbols, faded, everywhere at once. Still formatted, still editable, cursor stays put. Press it again and they hide.

### The editor owns its prompts
The editor gets told what kind of entry it's showing (a normal session or a finish review) and picks its own prompts for that. The prompt wording lives with the editor. This changes the editor hookup in `v1-core.md`, which only passed one prompt. It figures out which prompts I already used by looking for them as headings in the text, so nothing extra gets saved.

### Stars work like GitHub
`*` and `**` can make text italic or bold even in the middle of a word, same as GitHub. So `2*3*4` shows the 3 in italics. I'd rather match every other markdown app than make up my own rule.

### List dashes stay as dashes
Bulleted lists keep the `-` visible, just tinted in the accent color, like the test. No drawing fake bullets.

### ⌘B and ⌘I work
⌘B wraps what I selected in `**`, ⌘I in `*`. Pressing it again on bold text takes the `**` off. With nothing selected it puts the pair in and the cursor goes in the middle. Still no toolbar buttons.

### Prompts only show at the end
A faded prompt only shows on the empty last line of an entry, and only when the line above is empty too (or the entry is empty). So no prompts popping up between paragraphs when I'm reading back an old entry, and no new prompt right under one I just kept with Tab. I write my answer, hit Return twice, and the next one shows.

### Show markdown stays on
If I turn on "show markdown" and switch to another entry, it stays on. Less to think about.

### Writing Tools stay on
The Mac's Writing Tools (proofread, rewrite) still work in the editor. They only do something when I pick them, so they don't count as the app changing my text on its own. Inline predictions and math auto-answers are off though, since those type stuff for me and Tab would accept them.

### Entries open at the end
When I open an entry it scrolls to the end, with the cursor there, ready to add to it.

## 2026-12-04

### Comics build on Longbox
I've tracked comics a bunch of different ways, and [Longbox](https://github.com/peds24/longbox) is the one that's worked best. Comics in Remember should start from how Longbox finds them.

### I read single issues and collected editions
Both need to work. A single issue gets found by its barcode (the UPC plus the small add-on code), since that's the fastest way to get the exact issue back. A collected edition is a book with an ISBN, so it goes through Google Books and Open Library like any other book.

### I have a Google Books API key
Use it, so lookups aren't stuck on Google's shared quota. That shared quota was already used up the day we built lookup, so this matters.

### Comics are in v1
Nothing's shipped yet, so there's no reason to wait for a V2. Comics get folded into v1 before the first release.

### A comic tab is the series
The series is the thing I'm reading, like a book is. Each issue I write about gets its own entry. If I read an issue and don't feel like writing anything, I still move my spot forward to the newest issue I've read, without an entry.

### Moving forward without writing is a "mark"
A mark is an entry with no text that only saves where I stopped, like "Read #14". It doesn't get cleaned up for being blank, and the tab shows it as a thin line instead of a full entry. ~~Where I am is still the newest stopping point across all entries, so deleting a mark moves me back.~~ Changed 2026-12-04: for a series, where I am is the furthest issue I've logged (see "A series goes by the furthest issue"). Books still use the newest stopping point.

### ~~Issue numbers are a label plus a spot in the list~~
~~An issue's number is saved as text, like "14" or "Annual 1", so it shows the way the series prints it. Next to it goes the issue's position in the series' list of issues from the lookup, and that's what decides which issue is newest and how many are left. If I add an issue by hand there's no list, so the position is a best guess.~~ Changed 2026-12-04 after the review: see "Issue numbers are a label plus the Metron ID".

### Metron finds single issues
Same as Longbox. The UPC and add-on find the issue, and Metron's series issue list gives the order. It needs my free Metron login. If Metron's down or doesn't have the issue, I add it by hand.

### Keys and logins go in Settings and the Keychain
My Google key and Metron username and password get typed into a Settings tab and saved in the macOS Keychain, so nothing secret is in the repo or the app. Since the app is ad-hoc signed, macOS will probably ask to allow keychain access again after updates, until there's a paid account.

### A collected edition is its own tab
A trade or hardcover gets added by ISBN like a book and read by pages, so percent and pages left work. It's marked as a comic. It doesn't move the series tab forward. If I switch from trades to single issues mid-run, I add a mark on the series myself.

### Next issue: ask only if it's out
When I log an issue, if the next one is already out, ask me if I want to start it. If it comes out later, don't ask. Just tell me the date it's out and leave the entry open so I can keep writing.

### Comics design calls I signed off on
From the comics draft's technical plan:
- Books get marks too. `mark dune 142` saves "read to page 142" with nothing written.
- The command is `mark`, not `read`, so `r` still means `remember`.
- The model stays called `Book`, even for a series. Renaming it is churn for nothing.
- If the next issue has no date yet, I just get a note, not a prompt.
- The next-issue prompt is a banner at the top of the entry, not a pop-up.
- ~~The next issue is only suggested in a new entry. It counts once I accept it or write something, so opening an entry never counts as reading an issue.~~ Changed 2026-12-04: writing doesn't count as accepting it (see "If I didn't confirm the issue, ask").
- The comic icon is a built-in Mac symbol for now.
- A series tab matches on its Metron series ID, so scanning any issue of a series I'm reading finds that tab. Each issue's Metron ID goes on the entry or mark for it.

### Comics review calls
From the review of the comics design, 2026-12-04.

### Issue numbers are a label plus the Metron ID
An entry saves the issue the way it's printed ("14", "Annual 1") and its Metron ID. Where that issue sits in the series gets worked out from the saved issue list whenever it's needed, so refreshing the list never rewrites my entries. An issue I typed that isn't in the list yet lines up once it is.

### Check the next issue right away
When I log an issue, the next-issue check uses the saved issue list right away, with no waiting on Metron. The list refreshes when I open the series and it's more than a day old, when I hit "Refresh issues", and when I add a series. If an issue came out since the last refresh, I'll see it next time I open the series.

### If I didn't confirm the issue, ask
If I write about the suggested issue but never confirm it in the issue field, leaving asks "Which issue?" with it filled in. Enter saves it. A wrong issue never gets saved without me seeing it.

### Resume a stopped series
If I stopped a series and come back to it, adding or scanning it offers "Resume". That reopens my last reading right where I was, with my entries and spot. The day count keeps going from when I started.

### A series goes by the furthest issue
For a series, where I am is the furthest issue I've logged, not the newest entry. So a catch-up note about an older issue doesn't move me back. To go back, I delete the later marks. Books still use the newest stopping point.

### The command bar stays a text box
`mark` doesn't ask follow-up questions in the bar. `mark dune` without a page does nothing and shows a hint. A series mark saves and shows one line, like "Marked #15 · #16 is out". To start the next issue I use `write` or the banner in the main window.

### Finish and Stop reading both work on a series
Finish is for a run that ended, like a cancelled or limited series, and asks for a review and rating. Stop reading is for dropping it, and I can Resume later.

### No banner after the "Which issue?" sheet
That sheet only shows up when I'm leaving an entry, so there's nowhere to put a banner. The next issue still shows on the series overview's "Next" line.

### Small calls from the comics draft
- The saved issue list is sorted by release date, then issue number.
- The issue list is saved as one field on the series, not a record per issue.
- Comics get built in four steps (CA-CD) next to v1's build steps, starting with the kit before v1's step 3.

## 2026-12-07

### Debug builds get their own store
Debug builds save to `Remember-Debug.store`, next to the real `Remember.store`. That way running the manual checks, or anything else from Xcode, never touches my real notes. Release builds still use `Remember.store`.

### Commands look different from titles in the bar
Once the first word in the command bar is a command (`add`, `write`, and so on, or a short form like `w`), it turns the accent color in the plain system font. The title I type after it stays in Literata. That way `add project hail mary` doesn't read as one long title.

## 2026-12-08

### Scanning with the camera comes in now
When I'm holding the book or comic I don't want to type a title or 17 digits. So there's a camera button that reads the barcode. This changes the comics design, which said barcodes are typed in v1 and left the camera for later. Design: [`scan-and-add.md`](scan-and-add.md).

### Comics: read the printed add-on digits, and I confirm
The Mac can read a comic's main barcode but not the small add-on next to it, and the add-on is what says which issue it is. So the app reads the 5 digits printed above it as text. That can misread, so a comic always stops on a card that shows what it read and the issue it found, and I confirm it before anything gets added.

### Add and Scan go at the bottom of the sidebar
The main window gets "＋ Add" and a camera button at the bottom of the sidebar, like Reminders' "Add List". ＋ Add opens the add screen with a search box. I picked this over toolbar buttons, and over big buttons on the empty screen.

### A book's cover is my edition's, or a photo of it
I want the cover of the copy I own, not whichever edition Open Library shows first. So the cover comes from Open Library's record for my ISBN, then Google Books for that same ISBN. If neither has one, and I'm holding the book because I scanned it, Remember offers to take a photo of the cover. It never falls back to another edition's cover.

### Add by hand is the fallback, not the next step
On the add screen, "Add by hand" sat right under the last result, so it looked like the next step for that book. Now the results sit in their own box. When there are results, a small "Not in the list? Add it by hand" comes after the box. When nothing's found (or the lookup failed), it's a plain "Add by hand" button. Before I've searched for anything, it isn't there.

### Small calls in the GCD and search change
Claude made these while designing and building. I haven't gone through them one by one yet, so any of them can still change:
- A trade's title gets " Vol. N" when GCD numbers it, so Vol. 1 and Vol. 2 don't look like duplicates.
- A trade keeps Open Library's or Google's ID when they know it. Only a trade GCD alone found is saved as "gcd".
- GCD gets the official ISBN hyphens, then one more try with the publisher part a digit longer, since DC prints some that way. A miss costs 2 of GCD's 30 an hour.
- GCD gets at most 1 second more than the book lookup, so novels don't wait on it.
- A title search sends Metron at most 3 queries.
- 12 digits, typed or from a scan with no add-on, list the newest 10 issues of that run, from at most 2 pages.

### The add screen names the book, not the number
After I pick a result, the add screen's heading says "Add “Neuromancer”", or "Add “Absolute Batman #1”" for an issue. It never shows the ISBN or barcode I searched with, since I know books by their titles. Before I've picked anything it just says "Add".

### Adding a newer issue starts the series there
If I add a series from issue #2 and pick "Not now", I've read everything before it. So #1 counts as read and the series shows #2 as next, instead of starting me at #1. "Write about #2" and "Just mark it read" already put me at #2.

### The camera preview is mirrored
The scanner and the cover photo show the camera like a mirror, so when I move the book left it moves left on screen. That makes lining it up in the box easier. Only the preview is flipped. What gets read and saved isn't.

### Comics: keep Metron, add GCD for ISBNs, better search in the app
Metron stays for barcodes, issue lists, and covers. The Grand Comics Database comes in for looking up trades by ISBN, since Metron can't. No database does typo-tolerant search, so Remember will do that itself on top of looser searches. Design first.


### The window opens on "Where you left off"
Out of three looks (writing first, covers first, catching up first), I picked catching up. With nothing open, the main window lists what I'm reading: my last line, where I stopped, and one button to keep going. The command bar shows the same list before I type anything. The sidebar and tabs stay as they are. Design: [`pick-up.md`](pick-up.md).

### Getting back to "Where you left off"
A "Where you left off" row sits at the top of the sidebar, above Reading, and ⌘0 does the same from the menu. Before this, once a book was open there was no way back to the page.
---

## Still open

- **Chapters.** The book APIs give page counts but not chapter counts. If I pick chapters for a book, `add` asks how many there are. Without a count, a chapter book only shows which chapter I'm on, no % or chapters left. Need to confirm.
- **Reading pace.** For the time estimate, I'm thinking about 1.5 min per page that I can change in settings. Need to confirm.
- **The editor.** Hiding the markdown symbols while I type is the hardest part to build. Do a quick throwaway test of just the editor before building the rest around it.
- **Prompt text.** What the faded prompts actually say for a normal entry vs. a finish/review entry.
- **Exact theme colors.** Pull them from the screenshots when we get to the look.
- ~~**Signing.** For a smooth brew install the app needs to be signed and notarized by Apple. That means a paid Apple Developer account ($99/yr). Without it, macOS blocks the app on first open. Turns out iCloud sync needs the same paid account just to set up, so this blocks sync too, not only the release. Until then the app can run local only.~~ Decided: no paid account for now (see "Everything stays local").
- **Quarantine in the cask.** Since it's not notarized, should the brew cask clear the quarantine flag so it opens without the System Settings step? Easier, but it skips a security check for people installing it.
- **A new issue that's not in the saved list yet.** If I type an issue the saved Metron list doesn't have yet (it's a day old, say), it goes by its printed number until the list refreshes. When the list has a #0 or annuals, that number can land behind the issue I already read, so the series shows the older issue until the refresh. Options: keep it, put it right after the last lower issue in the list, or refresh the list as soon as I type one it doesn't have.
- **The "Next" line on a stopped series.** Right now the series overview only shows "Next: #16 · out now" while I'm reading it. Showing it on a stopped series too could help me decide whether to pick it back up.
- **Linking a trade to its series.** When I add a trade that GCD says collects #1-4 of a series I'm reading, should Remember offer to mark those issues read on that series? Left out of the GCD change.
- **Dock click with the window minimized.** A minimized main window doesn't count as open, so clicking the Dock icon shows the command bar instead of bringing the window back. Keep it, or bring the window back?
