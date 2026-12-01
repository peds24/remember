**Goal/Problem**
- cant remember too clearly what happens between reading sessions throughout my books/comics
- Id like a clean, writing focused UI where i can write some md formatted (not showing syntax) for notes about my current reads
- user adds books with metadata tools, this ads stat tracking
	- can update progress between sessions
		- comics progress per issues
	- shows books you read and stats, no backlog only current reads
## Features
- minimalist writing space think of bear or Ulysses focus modes
	- clean themes (TBD)
	- literata font
	- when you open a new entry to write, slightly faded text provides some prompts that fade when you begin to write, hit tab to keep prompt and write underneath

## Style
- binder style tabs for books/ comic series
	-> opens up to all entries written
- sidebar opens to entries then to books, think of notability storage or one note style system

## Flow
1. App opens to a minimalist view / command prompt (think spotlight search mac, raycon)
	- prompt entry where user can spit multiple key word commands:
		- `write [adds selector for book (keyword)]` : once user hits enter new entry for this book is created
		- `remember [book select]`: pulls up most recent entry for book, buttons on teh bottom can cycle through entries (back/forward) and new entry button to jump into writing
		- `add [book/isbn]` : adds book through keyword search APIs or isbn, propts if they want to enter a new entry
		- `finish [book]`: when book finished marks that in meta data, opens a reflective/review entry to record review. add start starting function /5
## Architecture
- Mac app first, mobile version later
- clean modern look

## Inspo
Bear
![Bear](attachments/inspo-bear.png)

Ulysses
![Ulysses](attachments/inspo-ulysses.png)
- instead of writing stats, show book stats: 
	- progress
	- pages/chapters left
	- time started/spent reading

## Themes
- Initially one dark and light theme:
- Light:
	![Light theme](attachments/theme-light.png)
- Dark:
![Dark theme](attachments/theme-dark.png)