# KindleUI

**A KindleOS-style interface for [KOReader](https://github.com/koreader/koreader).**
A Home screen with modules, a bottom navigation bar with the book you're reading, a Kindle-like
quick-settings panel as the top menu, Kindle-style settings pages and a vertically scrolling library.

Made for jailbroken Kindles, and works on any device KOReader runs on.

<p>
  <img src="screenshots/home.png" width="19%" alt="Home screen">
  <img src="screenshots/quick_settings.png" width="19%" alt="Quick settings">
  <img src="screenshots/library.png" width="19%" alt="Library with the KindleOS-style scrollbar">
  <img src="screenshots/settings.png" width="19%" alt="Kindle-style settings">
  <img src="screenshots/nav_group_menu.png" width="19%" alt="Navigation bar group menu">
</p>

*Screenshots are from the KOReader emulator with sample books.*

---

## Features

- **Home screen** with modules you arrange yourself, over several pages:
  - Currently Reading, Recent, To Be Read, Featured Collection, Author / Series Collection;
  - Two Columns, which puts any two modules side by side;
  - Highlight of the Day (with Quote of the Day built in), Clock, Reading Goals, Reading Stats, Reading Heatmap, Quick Actions and more.
- **Navigation bar** at the bottom:
  - a **Current Book** tab whose cover rises above the bar, like on KindleOS;
  - **groups** that open a Kindle-style menu (e.g. `Library ^` → Library, Authors, Series, Collections).
- **Quick settings** as the only top menu:
  - device name, time, date and battery;
  - round buttons;
  - brightness and warmth sliders (warmth uses the Kindle's own 0–24 scale).
  - A **KOReader** button opens KOReader's full menu.
- **Kindle-style settings**: full-screen pages, switches and chevrons.
- **Library**:
  - vertical scrolling with a KindleOS-style scrollbar;
  - browsing by author and series;
  - folder covers.
- **KindleOS touches**:
  - no "Opening file…" / "Closing book…" popups: the page stays on screen until the book is ready;
  - the flat chevron in the top bar;
  - the horizontal battery;
  - thin black progress bars;
  - book counts under collection titles.

## Requirements

- KOReader (tested with v2026.07). KindleUI is a plugin; nothing in KOReader itself is changed.
- Works best on a touch screen.

## Install

1. Download this repository: **Code → Download ZIP**, or a release.
2. Unzip it. The folder **must be named `KindleUI.koplugin`**; GitHub's ZIP names it `KindleUI.koplugin-main`, so rename it.
3. Copy the folder into KOReader's `plugins/` folder. On a Kindle that is usually `koreader/plugins/`.
4. If you use **SimpleUI** or **vertical_library_scroll**, remove them or leave them disabled. KindleUI replaces both; if they're still enabled it switches them off and asks you to restart.
5. Restart KOReader.

Coming from SimpleUI? Your Home screen, modules and bars carry over, because KindleUI reads the same settings.

## Getting started

- **Settings:** KOReader menu → Tools → **KindleUI**, the **Settings** button in quick settings, or a long press on a module or bar.
- **Quick settings:** tap or swipe down at the top of the screen. The **KOReader** button in it opens KOReader's normal menu.
- **Home screen layout:** Settings → Home Screen → **Edit Home Screen Layout** → Add Module.

---

## Quick settings (the top menu)

Tapping or swiping down at the top of the screen (Home, Library or while reading) opens the quick-settings panel, laid out like KindleOS:

- **Header.** The device name, the time and date ("18:07 • Sept 30, 2026") and the battery.
- **Buttons.** Round buttons with a label under each, filled when on, in equal columns; a shorter last row is centred.
- **Wi-Fi button.** Its label shows the network's name when connected, "On" when on but not connected, and "Off".
- **Sliders.** Brightness and Warmth, with the value above the knob and − / + on each side. Warmth uses the device's own scale, so on a Kindle it goes from 0 to 24, like KindleOS.
- **Closing.** Tap the up chevron, tap below the panel, or swipe up. The screen behind is dimmed.

Long-press a button to open its settings. The **KOReader** button is always there. You can rename it and change its icon, but it can't be hidden and its action can't change.

**Settings → Quick Settings** (also under Bars). Everything saves as soon as you change it.

- **Top menu shows quick settings only.** Switch it off to get KOReader's normal menu back.
- **Device name.** Read from the Kindle when possible; otherwise type your own.
- **Buttons.**
  - Add a custom button.
  - Arrange buttons.
  - Buttons per row (3–8).
  - Each button has *Show in quick settings*, *Show in*, *Name* and *Icon*. Custom buttons also have *Action* (any KindleUI or KOReader action) and *Delete*.
  - **Show in** (new in 2.0): *Everywhere*, *Only while reading* or *Only in Library & Home*. So quick settings can show, say, Rotate and a font button while you read, and Wi-Fi, Home and Library in the Library — from one list, in one order. The Buttons list shows where each one appears.
  - **Capture mode.** *Add a button from KOReader's menu*, or *Action → Pick from KOReader's menu (capture)*, opens KOReader's own menu. Go to any item, even one without a gesture action (a plugin entry, a setting…), and **long-press** it (tapping a final item works too): instead of running, it becomes the button's action. Long-press a **submenu** (e.g. a plugin under *More tools*) and the button opens KOReader's menu right at that submenu. Closing the menu cancels.
  - Built in: KOReader, Wi-Fi, Light, Dark mode, Rotate, Sleep, Screenshot, Search, Home, Library, Settings, Restart, Exit.
- **Slider options.** Brightness slider, warmth slider (on devices with warm light), − / + buttons.
- **Dim the screen behind the panel.**

**Icon picker.** Every symbol in KOReader's icon font, common ones first, searchable. It includes a KindleOS-style half circle for dark mode. You can also pick images.

**Gesture actions.** "KindleUI: Quick settings" and "KindleUI: KOReader menu".

## Home screen modules

Add modules from **Settings → Home Screen → Edit Home Screen Layout → Add Module**. Long-press a module on the Home screen to change its settings.

- **Currently Reading.** The cover, title, author, progress bar and reading stats.
  - *Show cover* can be switched off for a text-only card.
  - *Page progress* adds "Page 3 of 10".
- **Featured Collection.** Covers from one collection, with the number of books under its title. *Sort → Last opened* keeps the most recently opened books first, updated every time (the other sorts reorder the collection once).
- **Author / Series Collection.** Like a Featured Collection, but it shows one author or series from your library and shuffles to another each time you come back to Home ("Ali Hazelwood", then "A Court of Thorns and Roses"…).
  - Choose authors and/or series, the minimum number of books, and how often to shuffle (every visit, hourly, daily).
- **Two Columns.** Puts two modules side by side.
  - Pick the left and right module, or create a new collection just for that column.
  - Set the left column's width.
  - Rows of covers always show one row of two books in a column. Swipe them, or use the ‹ 1/3 › arrows next to their title, to see the rest.
  - The Clock can't go in a column; use its Column Width setting instead.
- **Reading Calendar.** This month as a calendar filling a page, like KOReader's statistics Calendar view: the books you read each day as grey bars with their titles (one bar across consecutive days), the time read per day, and today highlighted. Use ‹ › next to the title to go back through earlier months (› is greyed out on the current month); it opens on the current month every time you go Home. Tap the calendar to open KOReader's full Calendar view. Settings: *Height* (100% fills the page, so give it a page of its own), *Week starts on* (Monday or Sunday), *Show reading time per day*, section label. It needs the Reading statistics plugin.
- **Year in Books.** The books you finished each month of the year as a bar chart of covers: one column per month, the latest book on top and the others as slices underneath, with the count above. It reads from the Reading Log, so paper books and deleted ebooks are included; books without a cover get a placeholder (the title's initial) and sit under the books with real covers. Tap a month for its list: *+ Add a book to <month>* (a book on this Kindle with the date you read it, or a paper book), or tap a book to open, edit or remove it. Tap an empty month to add a book straight away. ‹ › go to earlier years. Settings: *Cover size*, *Show covers*, *Add a finished book*, *Open the Reading Log*, section label.
- **Monthly TBR.** A to-read checklist for each month. Each book has a checkbox that ticks itself once the book is marked *Finished*; you can also tick a book by hand (for books read elsewhere). Tap a book to open it, long-press it to remove it, move it to next month or edit the list. *+ Add books* opens your library as a checklist to choose this month's books; ‹ › go to other months (up to 3 ahead, to plan). You can also long-press a book in the Library → *Add to October TBR*. Settings: *Edit this month's / next month's TBR*, *Carry over unread books from last month*, *Books shown*, *Show covers*, section label.
- **Recently Finished (Reading Log).** Every book you finish, paper books included. Ebooks marked *Finished* are copied in automatically (title, author, date, pages), so they stay in the log after you delete the file. Tap *+ Add a book* to log a book on this Kindle (picked from your library, with the date you read it) or a paper book (title, author, pages, date). Tap a book to open it, long-press to edit or remove it; *See all* shows the whole log by year. Settings: *Add a finished book*, *Open the Reading Log*, *Import finished ebooks from earlier years*, *Books shown*, section label.
- **Book Spine Stack.** This year's finished books from the Reading Log as a pile of book spines, each as thick as the book is long, the latest on top; a new pile starts when one gets too tall. ‹ › go to earlier years; tap a spine for the book's details. Settings: *Height*, *Scale*, *Show titles on spines*, section label.
- **Bookshelf.** This year's finished books from the Reading Log standing side by side on wooden shelves, titles up the spines. Spine thickness follows the page count; ebooks still on the device take their spine colour from the cover, other books get a cloth colour. A new shelf starts when one is full; when the year doesn't fit, spines get thinner, then only the latest books are shown. ‹ › go to earlier years; tap a spine for the book's details. Settings: *Shelf height*, *Shelves*, *Spine colour from the cover*, section label.
- **Also Reading.** The other books you're in the middle of, drawn like the Monthly TBR: a small cover, the title, a thin progress bar with the percentage, and the author. The Currently Reading book is left out unless you ask for it. *All N ›* lists every book in progress. Settings: *Books shown*, *Order* (last opened, nearly finished first, just started first), *Include the Currently Reading book*, *Long press*, section label.
- **Highlight of the Day** (replaces Quote of the Day). One of your own highlights, a new one each day, in serif italics behind a thin black rule, with the book it's from underneath (cover, title, author, and the page number for PDFs). Tap to open the book at that highlight; ‹ › step through the others. *Source* picks what it shows: *My highlights* (book quotes until you have some), *My highlights and book quotes*, *Book quotes* (the title then reads "Quote of the Day"), *My quotes file*, or *My quotes file and my highlights*. If you had Quote of the Day on a screen, it is swapped for this module automatically, with the same source, width and frame. Settings: *Source*, *Quotes file*, *Lines shown*, *Serif italics*, *Long press*, section label.
- **This Week.** Seven bars, Monday to Sunday (or the last 7 days), with the time read over each bar and today underlined. The grey line under the title gives the week's total and your streak; the footer shows your best day and your daily average. Tap for Reading Insights, or the footer for the Streak Manager. Needs the Reading statistics plugin.
- **Reading Stats (At a Glance)** is drawn like the Monthly TBR now: big bold numbers with grey captions, split by thin rules, under an "At a Glance" title; they wrap onto more rows in a narrow column. It has one look only. For a card around it, use the same *Appearance → Frame / Background Opacity* as every other module (the old rounded tiles and their *Tile Opacity*, *Alignment* and *Text Size* settings are gone). Besides the reading numbers it has library numbers: *Library — Books / Authors / Series / Free Space* (with a usage bar) and *This year — Books*; tap Books, Authors or Series to open that view of the Library. (This replaces the separate "Your Library" module; if you had it, it turns into Reading Stats with the same numbers.)
- **Discover.** A handful of unread books from your own library, picked for the day, with their titles under the covers. ‹ › deal another handful.
- **List layout.** Recent Books, New Books and To Be Read now use the Monthly TBR look by default (one row per book: cover, title, author, progress bar, percentage, *See all ›*). Featured Collection, Author / Series Collection, Flat Library and Discover can switch to it too. Settings → *Appearance* → *Layout* (*List* or *Covers*) and *Books in list*.
- **And more:** Cover Deck, Collections, Clock, Reading Goals, Reading Heatmap, Quick Actions, Action List and Spacer.

Progress bars in modules are rounded and black. Quick Actions buttons are borderless grey tiles. Every module title has a smaller grey line under it, like the Monthly TBR's "3 of 5 read": the book count, when you last read the Currently Reading book, how many collections you have, and so on. The Action List uses the same rows as the Monthly TBR (left-aligned, a thin grey rule between them).

## Navigation bar

Settings → Bars → **Navigation Bar**: tabs, tab style (icons, text or both), sizes and more.

The bar is slim by default, like KindleOS's. Its height, icons and labels can all be resized there.

Its height follows the tab style:

- **Text only:** a compact bar that just fits the labels, like KindleOS with icons turned off.
- **Icons and text:** a little taller, with some space above the icons.
- **Icons only:** the standard height.

Changing the style redraws the Home screen to fit straight away.

### Current Book tab

Shows the cover of the book you're reading, rising above the bar like on KindleOS. Tap it to open the book.

### Groups

One tab can hold several actions and open a Kindle-style menu above itself. For example:
`Home   [Current Book]   Library ^`, where **Library** opens Library, Authors, Series and Collections.

1. Settings → Quick Actions → Custom Quick Actions → **Create Quick Action**.
2. Choose **Group of Quick Actions** and tick the actions, in order. Give it a name (e.g. "Library") and, if you like, an icon.
3. Settings → Bars → Navigation Bar → **Tabs** → Add Item → your group.

With text labels on, the group's name gets a small up chevron. The group's tab stays highlighted while you're in any of its places.

## Library

- **Vertical scrolling library** (Settings → Library). Swipe up or down to turn pages.
  - A KindleOS-style scrollbar sits on the right: a triangle at each end (grey when you can't go further), a thin track, and a black bar for where you are.
- **Unread / Read filter** (Settings → Library → *Unread / Read Filter*, on by default). A row of chips at the top of the Library, like on a Kindle: *Unread (n)* and *Read (n)*. Tap one to show only those books in every view (folders, All books, Authors, Series, Collections, Tags); tap it again to show everything. *Read* means marked Finished; *Unread* is everything else. It uses KOReader's own book-status filter, so the choice is remembered.
- **Back to where you were.** Going back out of a folder — a real folder, an author, a series, a collection, a tag, or a series stack in *All books* — returns to the page you were on, not to the top of the list.
- **Browse button** (top right of the Library): *All books*, *Authors*, *Series*, *Collections* or *Tags*.
  - The Library **remembers your choice**. Open a book, go Home, come back with the Library tab: you're back in the same view.
  - Back from the top of Authors/Series/Collections/Tags, or *All books*, goes back to showing all books.
  - Picking Authors, Series or Collections from a navigation bar group is remembered too.
- **Collections view**, drawn like Series: one folder per collection, shown as a stack: the first book's cover with stacked edges, the book count and the name. It follows the Library's list / mosaic mode. Tap a collection to see its books, in the collection's own sort order.
  - Long-press a collection for *Open collection (sort, filter…)* (KOReader's own collection screen), *Manage collections* (create, rename, delete…) and, where it applies, *Set folder cover*.
  - The navigation bar's Collections action opens this view too. It replaces the `2-collections-mosaic.lua` patch.
- **Shuffle sort** for collections: open a collection (long-press → *Open collection*), tap the menu icon → *Sort by* → **Shuffle**. Its books get a new random order every time Home opens (so Featured Collection shows different covers), every time you open the collection, and when you tap Shuffle again. Any other sort method turns it off. It replaces the `2-collection-shuffle.lua` patch.
- **Group series in All books.** Turn it on in the browse button (*Group series in All books*) or under Settings → Library → *Group Series in All Books*. The books of a series become one stack among your other books, like on a Kindle, sorted with the sort method you chose: by title a series sorts under its series name, by date under its most recent book. A series with a single book stays a plain book.
- **"Last opened" sort.** In the library's *Sort by* menu: books you opened most recently first, using KOReader's reading history (more reliable than KOReader's "last read date", which depends on the file's access time). Books never opened come last; with *Group series in All books* a series sorts by its most recently opened book.
- **Authors sorted by last name** ("Hazelwood", "Le Guin", "Maas"…) but shown as "First Last". "Herbert, Frank" is shown as "Frank Herbert". Switch it off under Settings → Library → *Sort Authors by Last Name*.
- **Browse by author and series**, folder covers, series grouping and more (from SimpleUI).
- **Add to Reading Log.** Long-press a book → *Add to Reading Log…* logs it with the date you read it (title, author and pages filled in). Books already in the log show their date, and the button opens the entry for editing.
- **Finish date.** When you mark a book *Finished* (in the Library, at the end of a book or in the book's status screen), KindleUI asks when you finished it: *Today* or *Another date…*. The date goes to KOReader and the Reading Log. Switch it off in Recently Finished's settings (*Ask for the Date When a Book Is Marked Finished*).
- Author and series views don't show the "Page x of y" line at the bottom, so it can't sit behind the Current Book cover.

## Opening and closing books

KindleUI hides KOReader's "Opening file…" popup and the "Closing book…" notice. The current page just stays on screen until the book has opened or closed, like on a Kindle. Error messages still show.

To get the popups back, switch off Settings → Behaviour → **Hide Opening / Closing Popups**. The *Closing Book Notice* option then works again.

If you used the separate `2-no-open-close-popup.lua` patch, you can delete it.

## Sleep screen progress

Settings → Style → **Sleep Screen Progress**: a plain bar on the sleep screen showing how far you are in the book — no text, no numbers, like looking at a closed paper book. It's painted on top of whichever sleep screen you use (cover, image, blank…). Choose the position (bottom, top, left or right edge), thickness, distance from the edge and color, and optionally show the unread part faintly. The bar follows the book you're reading, or the last book you read. It keeps its chosen color in dark mode too.

## Status bar

The top bar shows the time, Wi-Fi and a horizontal KindleOS-style battery. Status Bar → "Kindle-style battery" switches back to the classic icon.

On the Home screen and in the Library, a flat Kindle-style chevron in the middle means you can swipe down for quick settings.

---

## FAQ

**The plugin doesn't show up.**
The folder must be named exactly `KindleUI.koplugin` and sit directly inside `plugins/`.

**Can I still use KOReader's normal top menu?**
Yes: use the **KOReader** button in quick settings, or switch off *Top menu shows quick settings only*.

**Where are my settings stored?**
In KOReader's `settings/` folder:
- `simpleui/sui_settings.lua` for the Home screen, bars and modules;
- `kindleui_quicksettings.lua` for the quick-settings panel.

Settings → About KindleUI has backup and reset.

**Does it update itself?**
No. Download new versions from this repository.

## For developers

KindleUI started from SimpleUI. The main additions:

| Path | What it is |
| --- | --- |
| `features/quickpanel/` | The quick-settings panel: panel, sliders, buttons, settings pages, icon picker, device name. |
| `features/kui_topmenu.lua` | Makes the panel the top menu. |
| `features/kui_vertical_scroll.lua` | Vertical library scrolling and the scrollbar. |
| `features/kui_book_notices.lua` | Hides the opening / closing book popups. |
| `features/library/kui_author_names.lua` | Author last-name sort keys and "First Last" display. |
| `features/library/kui_collections_view.lua` | Collections as a Library browse view. |
| `features/library/kui_collection_shuffle.lua` | The Shuffle sort method for collections. |
| `features/library/kui_last_opened.lua` | The "last opened" sort method. |
| `features/library/kui_status_filter.lua` | Unread / Read filter chips in the Library. |
| `features/library/kui_back_position.lua` | Back out of a folder to the page you were on. |
| `screens/kui_navbar_dropdown.lua` | The group menu on the navigation bar. |
| `modules/module_two_col.lua` | Two Columns. |
| `modules/module_meta_row.lua` | Author / Series Collection. |
| `modules/module_calendar.lua` | Reading Calendar. |
| `modules/module_year_books.lua` | Year in Books. |
| `modules/module_month_tbr.lua` | Monthly TBR. |
| `engines/kui_list.lua` | The Monthly TBR look, shared: list rows, footer line, number tiles, tap / hold handling. |
| `modules/module_also_reading.lua` | Also Reading. |
| `modules/module_highlight.lua` | Highlight of the Day (and the old Quote of the Day; `module_quote.lua` is now only its data). |
| `modules/module_this_week.lua` | This Week. |
| `engines/kui_library_stats.lua` | Library numbers for Reading Stats (books, authors, series, free space). |
| `infra/kui_migrations.lua` | One-time moves: Quote of the Day → Highlight of the Day, Your Library → Reading Stats. |
| `modules/module_discover.lua` | Discover. |
| `modules/module_reading_log.lua` | Reading Log (paper + ebooks) and the Recently Finished card. |
| `modules/module_spine_stack.lua` | Book Spine Stack. |
| `modules/module_bookshelf.lua` | Bookshelf (books standing on shelves). |
| `features/kui_sleep_progress.lua` | Progress bar on the sleep screen. |
| `engines/kui_kobo_tiles.lua` | Shared shuffle logic (and the older Kobo-style shelves). |
| `infra/kui_chevron.lua`, `infra/kui_battery.lua` | The chevron and the horizontal battery. |

SimpleUI's self-updater is disabled so it can't install SimpleUI over KindleUI.

## Credits

- **[SimpleUI](https://github.com/doctorhetfield-cmd)** by doctorhetfield-cmd. KindleUI is built on it: the Home screen, modules, bars, library features and settings window (MIT).
- The quick-settings panel was inspired by the idea of **Neo QuickSettings**. KindleUI's panel is its own code.
- Icon font: Nerd Fonts Symbols, bundled with KOReader.
- **KOReader** and its contributors.

Kindle and KindleOS are trademarks of Amazon; Kobo is a trademark of Rakuten Kobo. KindleUI is an independent project and isn't affiliated with Amazon, Rakuten Kobo or KOReader.

## License

[MIT](LICENSE). The SimpleUI copyright notice is kept, as its license requires.
