# Changelog

User-facing release notes. Detailed technical history is preserved in [the development archive](docs/development/CHANGELOG.md).

## Unreleased

- **Paste photos** — Add images from the Android keyboard or Windows clipboard while writing, without losing your place.

## v2.16.0

- **Home menu** — The profile menu now uses the same smooth animation and backdrop as the hold menu, keeps the avatar sharp and fits its contents more compactly.
- **Home View** — Open control management directly from the panel. Card view and size have separate visual groups.
- **Folders** — Opening a card inside a folder dims Home more strongly, while preserving the normal dimming inside the folder.
- **Assistant and Recap** — Choose response and recap styles inline, without opening a separate dialog.
- **Profile and appearance** — Save appears only when profile details change. Birthday countdowns share the same design in Settings and Profile. Card appearance has its own page under Advanced.

## v2.15.5

- **Home View** — The profile avatar now opens Settings, Private Vault and Home View from the bottom dock. Switch Light, Dark and Night and preview Home layout changes live. In Appearance settings, show, hide and reorder the controls or restore their default arrangement.

- **Profile** — The Settings header is cleaner, with a larger avatar and centered details. The constellation stays on the Profile page, where the duplicated bio has been removed from the header.

- **Motion and effects** — Live blur is the default, with adjustable strength and dimming and individual reset controls. Motion and effects settings are now available under Appearance > Advanced.

## v2.15.4

- **AI settings** — Assistant and Recap settings are more compact, with clearer controls and a creativity slider. Memory settings are kept in the Assistant section.

- **Appearance** — Card appearance and app icon settings are grouped under Advanced. The Home layout panel has a clearer border while keeping the live preview visible.

- **Smoothness Lab** — Compare the original and optimized blur, adjust blur intensity and background dimming, and choose gradual or instant blur transitions.

- **Assistant settings** — Rapid changes to separate capabilities are retained. The name field supports mixed-direction editing and the creativity control fits narrow screens at large text sizes.

- **Mixed writing** — Both editors follow rendered line edges for mixed Persian and English, including wrapped text and selection handles. Undo now replays cuts at the original selection.

- **Recap** — Refresh from Home or the Android widget. Both show the same result, and the widget shows progress while it updates.

- **Code previews** — Long lines wrap by default. Switch to sideways scrolling or read Diff and Patch files with highlighted changes.

- **Home filters** — Combine content types live, including cards inside folders, or show folders alone.

## v2.15.3

- **Recap and Daily Nudge** — Repeating reminders are read at their next ring (or today’s unanswered slip) everywhere, and answered one-offs stop waiting immediately. **Brief**, **Standard**, and **Full** now differ in time horizon, library coverage, topic balance, and analytical depth (not just length), with topic-diverse selection, preserved note titles and attachment counts, deduplicated lines, calendar-day overdue spans, clean silence handling instead of false refresh errors, and offline access to Recap settings. Daily Nudge now shares one urgency order with exact recurring-item times and hourly progress, pulls real recent thoughts for its optional idea line, skips paraphrased Recap lines, shortens useful long recap lines instead of dropping them, and adds a local **Preview today’s nudge** sheet in Settings.
- **Assistant** — Now manages Archive, scheduled notes, Home folders (including reading folder contents), captions, emoji reactions, thread management, tag deletion and merging (with exact note counts), and recurring skip, snooze, pause, and resume. Supports 17 more app, calendar, recap, Home layout, and assistant settings, plus Undo for reversible actions, per-line dismiss on confirmation cards, New conversation, Save as note, Regenerate, conversation search, and a live provider and context summary in the header.
- **Assistant accuracy & privacy** — Better natural-language and Persian search, Solar Hijri dates in the clock, no duplicate notes sent per turn, caption-safe edits on media/link notes, read-only protection for archived notes, live context-limit updates, fresh per-step batch execution, lossless attachment/reminder/metadata preservation on compatible merges and checklist conversions, confirmation gating and revalidation for sensitive tag/folder deletions and merges, Undo preserved after partial failures, stale-Undo checks that never overwrite newer edits while preserving chained reverse-order Undo, and clearer refusal messages.
- **Folders** — See two item previews beside the name in List and below it in Grid. The folder picker opens without moving the hold menu. Inside a folder, the last note you opened is outlined. Tap empty space to clear your selection.
- **Covers** — Tap the round icon to select a covered note. Cover text stays vertically centered.
- **Plan** — The calendar slides more smoothly between views. **This month** appears next to Filters when you browse another month.

## v2.15.2

- **Device sync** — Experimental device sync is temporarily paused. Local notes and backup remain available.
- **Recap** — Choose **My own brief** to describe the tone you want. Previous tone presets no longer affect your recap.
- **Home** — Cards glide into place after a deletion or Undo. Hold a note to choose a folder beside the menu. Renaming a folder or changing its cover keeps it in place.
- **Calendar filters** — Pick event sources with a tap. Hide all modules together and bring them back with your choices intact.
- **Depth effect** — Depth starts off. You can turn it on in the lab.
- **Folder covers** — Covers fill the card. Tap the round icon to select a folder or the rest of the cover to open it.
- **Day preview** — Tap a date to see its events in the calendar. Tap it again for the full month, or choose **Go to day plan** to change days. Flow and Timeline now show the same quiet day and preview the next day only when it has events.

## v2.15.1

- **Home folders** — Tap the round folder icon to select it without losing the preview. Swipe to pin or delete. A date group with folders lets you choose whether to keep their contents.
- **Plan calendar** — Larger day numbers and saved filters make a busy month easier to read. Recurring payments show their titles while amounts stay hidden.
- **Detail transitions** — Opening and closing note details now avoids redundant clipping and reuses rendering layers while preserving the depth and blur effects.

## v2.15.0

- **Search and note capture** — Keep saving notes while search updates its index. Long timelines load older notes with fewer interruptions.
- **Faster Home** — Home opens sooner during search index updates. Returning from Settings and refreshing the daily summary take less work on busy timelines.
- **Calendar history** — The calendar keeps completed notebook deadlines and logged doses after schedule edits, and shows midnight parking expirations at 00:00.
- **Monthly agenda** — Swipe up on the Plan calendar to see the whole month’s events. Open details without losing your place, or tap a date to go straight to that day.
- **Home folders** — In the time view, folders appear alongside notes. Hold a folder to manage it. Search, filters and grouping by tag or type show individual notes. Undo a move or deletion to restore the previous layout.
- **Folder actions and previews** — Undo keeps later moves intact. Folder previews are clearer with large text, short grid rows stay compact, and large folders reopen faster. Copying, sharing or adding a tag ends selection after success.
- **Folder restore and layout** — Restoring a note from Trash keeps it on Home even if you later undo a folder deletion. Folder previews and pages now sort closely timed notes correctly, and grid rows inside folders fit their content.
- **Plan Undo** — Undo completed reminders and bulk moves in Plan. Later edits are preserved.
- **Home and media polish** — Home cards keep the full time label. Photo and video corners are rounded. Save to device appears for available files and code snippets. Both month views can show the second calendar below each day. Home layout previews stay undimmed while you change the layout or theme.
- **Performance** — Opening the app, loading older notes, switching pages and opening note details take less work, including when Landscape and blur effects are enabled.

## v2.14.4

- **Smoother Android refresh rate** — On Android devices with multiple refresh-rate modes (90/120 Hz), Nex now requests the display's highest smooth refresh rate while respecting Battery Saver and your system refresh-rate limit.
- **Faster page & note opening** — Opening Settings, Plan, Library, and note details now skips unnecessary first-frame work and avoids repainting pages while sliding, reducing opening hitches.
- **Smoother scrolling & depth transitions** — Home scrolling stays steadier with Landscape on and across photo tiles, and opening or closing note details does less redundant graphics work.

## v2.14.3

- **Card appearance** — Customize borders, gradient, color strength and corner roundness in Appearance settings, with live previews, redesigned sliders and individual color-strength and corner resets.
- **Card covers** — Enable Cover in Gestures and menus, then hold a note to add a solid-color cover with your own short text and text color. The cover changes only the card, not the note.
- **Random theme** — Shuffle the List or Grid layout along with appearance mode, theme and accent.
- **Plan** — Today is centered in the bottom seven-day ribbon; swipe one day at a time, or move smoothly between months in a stable-height calendar. Flow and Timeline share a compact sliding switch.
- **Modules** — Single-choice controls use a compact sliding selection capsule wherever the choices fit, with stable button positions.
- **Developer Lab** — Added Android display-rate diagnostics, an animation benchmark and detailed first-frame timing reports. Opening pages and note details also avoids some unnecessary work.

## v2.14.2

- **Random theme** — Shuffle the appearance mode, theme and accent together, with 50 curated colors including every theme’s own accent.

- **Plan** — Redesigned into a compact hybrid daily planner with a quiet 7-day ribbon, expandable month calendar, Flow and Timeline views, overlap review, overdue triage, and quick add with smart date and time detection. Free-time suggestions now round past busy periods that end a fraction of a minute after a quarter hour.
- **Plan & tools** — Active tools with due dates now appear in Plan while keeping financial and health details private and protected from automatic or bulk moves.
- **Calendar & dates** — Added a subtle secondary date alongside the primary date in Plan, enabled by default with a toggle in Language & Calendar settings.

- **Landscape** — The edges blend smoothly into the blurred background while note details are open, and the brief white seam when returning from Settings is gone.

- **Quick capture** — The discard button fades in and out in the upper corner, leaving more room to write without shifting the editor. Code always uses a left-to-right field with an English hint and the bin on the right. Confirming deletion of the whole draft returns you Home with a smoother confirmation dialog. The selected capture type now glides smoothly between the four choices.

- **Developer Lab** — Compare Home scrolling and page transitions with Landscape on or off using on-device frame reports.

- **Developer diagnostics** — Experiment with note-card borders, gradient, color intensity and corner roundness, and restore the original appearance at any time.

## v2.14.1

- **Note details** — The blurred background catches up after changes, and tag buttons are easier to tap.
- **Note details** — Faster opening and closing motion, with the original curves and effects preserved.
- **Landscape** — Fixed a brief white edge when returning from Settings and white margins when the Home screen recedes.
- **Card marks** — All emoji marks are decorative; the fire mark no longer changes recap or daily nudge priority.
- **Screen layout** — View and card size share a control, the redundant text-size control is gone, and Random theme chooses a fresh combination of theme and appearance mode.

## v2.14.0

- **Home** — Pull down to refresh the classic Home again; Landscape keeps its dedicated recap refresh.
- **Card menu and attachments** — The hold menu and mark picker respond faster, and attachment count and size sit together.
- **Appearance** — Appearance mode, theme and accent are grouped at the top. Four-option choices fit on one row, and three themes are available directly with the full gallery one tap away.
- **Landscape** — Find Landscape at the end of Personalization; the scene responds a little more to phone tilt.
- **Developer diagnostics** — The smoothness lab is kept available outside normal Settings.
- **Quick capture** — Tap the small bin in the text box to discard a draft and keep writing in the same panel.
- **Landscape** — The recap keeps its rounded corners during swipes. The profile ring stays the same size and the greeting and toolbar are easier to read.
- **Damavand** — The landscape now holds its last frame while an item opens or closes and resumes motion after the return from Settings or another page.
- **Note details** — Opening and closing an item after visiting Settings avoids rebuilding Home. Closing also skips more blur work behind opaque panels. The smoothness report now shows how often Flutter finishes rendering frames.

## v2.13.6

- **Smoothness lab** — Depth and blur can be switched independently, and an on-device diagnostic reports opening and closing frame timings separately.

## v2.13.5

- **Note details** — Reduced repeated media and text-file checks while opening items, and made optional deferred loading available to isolate expensive work during the opening motion.
- **Faster everyday interactions** — Switching Home layouts, scrolling, searching, filtering, editing long notes and checklists, cropping or annotating photos, opening Settings, and changing themes or language now do less redundant work, while keeping all existing visuals and animations.
- **Smoothness lab (Temporary)** — Added a temporary diagnostic page in Settings to test note-detail depth, blur, open/close timing, animation curve, and deferred loading independently, with instant reset to defaults.

## v2.13.4

- **Note details** — Closing a note now waits for the sheet to finish leaving before re-reading the row and refreshing Home, and the background blur skips the frames where it would be invisible. Closes — from Home or a collection — keep their motion smooth, with no change to the depth design.

## v2.13.3

- **Note details** — Reduced repeated text processing, media file checks and database reads when opening and closing items, while keeping the existing depth, blur and animation design. Attachment space is reserved while loading to reduce layout jumps.
- **Landscape (Beta)** — The scene pauses while another page or sheet covers it and refreshes the device time when you return, including the first minute change.
- **Reliability** — Refined the backdrop during interrupted swipe-to-close gestures and improved handling of missing media and empty checklist translation sources.

## v2.13.2

- **Landscape (Beta)** — A dedicated page in Settings → Personalization → Landscape replaces the separate Damavand module. The preview uses the same scene and sample Home greeting, date and search bar. Show on Home is off by default and is now managed here rather than in Screen layout.
- **Make it yours** — Leave Customize off to follow the device time and season. Turn it on to choose and save the time, season, simulated weather, wind and motion speed offline; the same choices appear on Home. Motion can be stopped. The page warns that animation may affect battery life and smoothness.
- **Damavand on Home** — Removed the colour wash over the landscape. Text and controls adapt to the scene's light; scrolling preserves the theme background and rounded edge above the tags. Search hides the landscape and returns you to the same place in your notes and recap when closed. The richer scene pauses its motion while scrolling, hidden or covered.

## v2.13.1

- **Damavand on Home** — Swipe across the mountain to switch between your greeting and recap. Scroll long recaps in place without moving your notes. Reach pinned tools, due dates and tips at the foot of the mountain. Tap refresh beside the last update time to get a new recap. Closing search restores your place in the recap; with large text you can open the full recap in a separate panel. Turn Damavand off in Screen layout to return to the plain Home.

## v2.13.0

- **Smoother interactions.** Note details open with more coordinated motion. Long notes, file previews, photos, search, library collections, the profile and the assistant also need less processing while you use the app.

- **Simpler gesture settings.** Removed the mock preview from Hold menu settings. The menu and its customization still work as before.

## v2.12.24

- **Gestures and menus.** Swipe, flick and hold settings now have separate cards. Preview both shortcuts on the + button and the menu that opens when you hold a note.

- **Conversations and drafts.** Nex asks before deleting a conversation or replacing your edits with a habit template or a saved set in Prompt Studio.

- **Finding what you need.** Habit filters reveal matches in folded sections. Module search makes its scope clear, and journal statistics name the month you selected.

- **Forms and tags.** Long forms bring errors into view. Name prompts stay open for corrections, and long tags fit on narrow screens.

- **Home layout.** Tap your profile photo to switch between list and grid, group notes or change card size. The menu stays open so you can see each change on Home.

- **Android notifications.** Reminders use a compact preview that expands into separate lines for lists, without extra blank rows. Reminder buttons follow the app language when reminders are refreshed. Text alignment also follows the reading direction in daily nudges, downloads and Quick Capture.

- **Item details.** The page behind an item gently recedes and blurs again. The edges and the area under the Home logo blend with the page during the transition.

- **Marks and grid.** A check identifies the selected mark in the picker. The outline of the last-viewed card stays behind its mark, and the grid icon is outlined to match the list icon.

## v2.12.23

- **Card marks.** Hold a card to pick a mark, or tap the arrow to open all 20 beside the card. In item details, use **More actions → Mark**. Pick the same mark again to remove it. Formerly urgent items now show 🔥.

- **An animated Damavand, offline.** Explore times of day, four seasons and eight kinds of weather. Gently tilt an Android phone to see the foreground move against the peak; sunlight and moonlight shimmer on the lake.

- **A fresh look for the converter.** Dates, Units and Sizes put results first, with redesigned pickers and inputs that stay in reach when the keyboard opens.

- **Home cards move into place.** When you filter, archive or bring back items, the cards move smoothly into their new positions while keeping your place when appropriate.

- **Item details open more smoothly.** The page or panel just behind the item recedes, including when you open it from Search, Archive or Calendar. Opening photos, videos and long notes does less work as the panel rises.

- **Smoother theme changes and photo-card edges.** Switching between Light, Dark, Night and patterned themes is smoother, and bright photos are less likely to show a thin line along their edges while scrolling.

- **Three in-app notices, one stack.** The third notice is now a smaller, fainter capsule instead of just an edge. The stack slides forward as each notice leaves.

- **Profile photos are easier to adjust.** Your framing stays in place when you rotate or mirror the photo, and Save is next to both tools.

- **Smoother full-screen photo transitions.** Pulling down brings the previous screen into view; opening a photo or tapping Back uses a gentle fade.

- **A warmer English welcome.** Your name fits naturally into the greeting, both in built-in lines and AI-written ones.

- **Cleaner icons.** Pinned grid cards no longer repeat the pin icon, and the red update dot sits closer to the Settings gear.

## v2.12.22

- **Home recedes gently when you open a note.** Rounded corners, soft blur and a tint that follows your accent colour keep the note in focus. Home returns to its normal size when you close the sheet.

- **Frame your profile photo before saving.** Pinch and drag inside a circular guide, or rotate and mirror the picture before replacing your avatar.

- **In-app alerts move up as a stack.** The next alert is smaller and dimmer, and the third shows only a slim edge. As the front alert leaves, the others slide forward. Only the front alert is interactive, and taps on the previews don’t reach the screen underneath.

- **In-app messages don’t replay after a break.** When you return to Nex, only messages whose time hasn’t passed can still appear.

- **Pulling a photo down reveals the previous screen.** If you let go before closing it, the background darkens smoothly as the photo returns.

- **The card dissolve works from the hold menu.** Deleting a note from that menu now dissolves the card itself, just like deleting it from the selection bar.

- **Unpinning in Home closes the gap smoothly.** The next cards fill the space, even when removing the final pinned card. Your place stays put when the shelf is offscreen.

- **Consistent rounded scroll edges.** On Home, cards keep a rounded scroll edge before tags stick; once they stick, the curve sits below the tags without cutting them off. More settings and module pages now use the same style, with their controls kept in place.

- **In-app messages are more compact.** The alert capsules are shorter and no longer cast a shadow.

- **Recap refresh feedback is shorter.** If the recap cannot refresh, Nex says so in one line and leaves the existing recap visible.

- **Quick captures stay in order.** When two notes are saved within the same millisecond, the newer one appears first on Home and in filtered lists.

- **Word by Word keeps the keyboard open** as the review panel slides away during a search and returns when you clear it.

- **Medicine shows the same next dose** in the cabinet, quick view and Today throughout the scheduled minute.

## v2.12.21

- **Word by Word is quicker to use.** See meanings and examples in the list, add a missing word straight from search, and keep Save within reach. Returning to the same search restores its draft without replacing your existing draft.
- **A gentler card deletion.** On mobile Home, deleted cards dissolve into particles. Consecutive deletions keep moving smoothly, and undo is available as soon as the deletion is saved.
- **A smoother, more compact Home.** Tags and note groups use less vertical space, the empty screen fits smaller phones better, and filters and the dock change with gentle transitions. Opening and scrolling a large library do less work, with card motion preserved.
- **Module panels close more smoothly.** Swipeable panels close directly from where you let go. Use the top handle instead of a separate Close button; unsaved-change prompts still apply.
- **Module tabs feel consistent.** The same sliding selection indicator is used across modules, without the grey tap flash or changes to existing swipe gestures.
- **Expenses calendar arrows follow the reading direction.** Month and year controls move in the expected direction in Persian and English.
- **Breathing help in Habits uses the Pause animation.** Open Need help in a quit habit to use the same calm breathing visual without leaving the panel.
- **Home details are tidier.** Persian greetings are smaller and more conversational, the update badge follows Settings in the dock, and category headings no longer flash grey. The rounded scroll edge stays clear of the tags.
- **More settings screens have the rounded scroll frame.** It now covers pages such as Assistant, About and Brief. Photo details are also cleaner: tap-to-enlarge still works without the hint below the picture.

## v2.12.20

- **A smaller Persian greeting.** The Home greeting takes up less space on both regular and short screens. English is unchanged.
- **Cards close the gap when you pin a note.** In Home list and grid, the remaining cards move into the old spot like a normal deletion, without jumping away from where you were reading.
- **Record returns in My Installments.** Log a confirmed reduction or cancel open instalments, record any refund you received separately, and keep the original payments in history.
- **A clearer start in Notebooks.** Search templates by the fields they contain, preview a template before naming your notebook, and see the source notebook’s name when you open an entry from Today’s Desk.
- **Medicine Today at a glance.** See the next scheduled dose and what’s already logged. Record a dose, undo it from the receipt, and see the recording time beside the plan. Removing a log from Today asks for confirmation.
- **Converter results are clearer to copy.** Clearing or invalidating a date or number removes the old result and disables Copy. Unit names stay whole on narrow screens, and Copy confirms the result with a check mark. If you change the input while copying, the confirmation and the copied history entry belong to the result you actually copied.
- **Warranty status at a glance.** Each row spells out its status and end date, including when a date is unavailable.
- **Habits: every tap answers back.** Checking a habit off, adding to an amount or changing an amount now shows a short confirmation with Undo, so an accidental tap is one touch away from being put back. Changing an amount on a habit’s page no longer says the check-in was removed.
- **Habits: a gentle welcome back.** After a few days away, Habits offers to mark those days as rest days so the streak stays safe, or to start fresh from today. Undo removes only the rest days just added, without reverting later edits.

## v2.12.9

- **Keep your place when pinning.** Pinning or unpinning a note in the middle of Home no longer shifts the current reading position.
- **Rounded edges follow the cards.** Scrolling content now keeps its rounded cut at both ends, aligned with the card margins rather than the screen edges. The Home refresh panel follows those same margins and corners.
- **Clearer Home group headings.** Date groups show their note count just like type and tag groups. On narrow screens the count switches to a number to leave room for the title.
- **A complete checklist ring.** The progress ring stays fully visible at every grid card size.
- **Updated Persian typography.** The Home greeting uses Dastkhat with joined dots. Persian articles use Vazirmatn; English fonts are unchanged.

## v2.12.8

- **Home cards stay visible after pinning.** Pinning or unpinning no longer leaves a blank area that only clears when you scroll.
- **One rounded scroll frame on Home.** Smart recap and note cards scroll behind the same frame, while the top and bottom controls stay in place. When the tag row sticks, it uses a solid background and a rounded edge over the scrolling content.
- **Consistent scroll frames on main pages.** Settings, Modules, Library, Plan and similar pages use the same rounded frame without moving their fixed controls.

## v2.12.7

- **A smoother path from capture to saved note.** Quick capture fits better on small screens. If a Home filter hides a note you just saved, tap **Show** to find it.
- **Steadier month calendar.** Selecting a date highlights the day without flashing the entire week.
- **Refresh Smart summary without opening Nex.** Tap refresh on the Android widget to update it on the home screen.
- **Home fits narrow screens better.** Search keeps space to type, the navigation bar fits without overflowing, and the Home layout panel no longer needs a separate close button.
- **An empty Home stays up to date.** The date and greeting refresh at midnight even when there are no notes.
- **Module changes are easier to see.** The ring and dots around a module icon return when adding or removing it, alongside the card’s color animation.
- **Tidier attachments and tags.** Attachment size sits beside the heading. Existing tags have their own heading and a compact plus button; empty notes keep the original action.
- **A more compact Nex AI panel.** Before there’s a result, the AI icon and tools share a row with even spacing and no redundant text.
- **Clearer haptic feedback setting.** The name now reflects that it controls feedback beyond capture; the setting works as before.
- **More consistent page edges.** Cards keep their rounded corners at the scroll edges across Home, Settings, Modules, Library, and other lists. Plan uses the same fixed header and keeps the calendar clear of the status bar.
- **Keep your place on Home.** Clearing filters or leaving search restores your previous scroll position. Search results update when you delete a note or undo the deletion.
- **Read and edit item details more easily.** Checklist rows are easier to tap, the details dialog scrolls on small screens, and long notes and Markdown are easier to read. Unsaved caption edits stay available if saving fails.
- **Clearer handling for media and shared files.** Missing or unreadable media shows a message instead of a blank viewer. Audio and video no longer play over each other, and shared files keep their names.
- **More reliable reminders and scheduled notes.** Editing a scheduled note starts with its saved date and time, and editing a recurring reminder preserves its time. Plan shows the next occurrence for past repeats, and notifications reopen the intended item more reliably.
- **Manage modules with fewer taps.** Hold an installed module to pin or unpin it. Its management panel lets you open, pin or remove it, and upcoming dates in Home shortcuts refresh when you return to Nex.
- **Clearer backup counts and notification settings.** The backup count updates when you return to Settings. Capture from notifications stays off if you deny Android’s notification permission.
- **Preview Plan’s Android widget.** The widget gallery now shows Today in Plan, and rapid filter changes keep the last selection.

## v2.12.6

- **Clearer Home layout choices.** The Home layout panel names each choice and highlights the one in use.
- **More room for large text on small screens.** Home layout and the note toolbar give labels more room, and Home keeps the date readable.
- **Keep your place on Home.** Note groups update at midnight, changing grouping preserves the note you were reading even under its second tag, and a pinch leaves selected cards in view.
- **Search and menus fit smaller screens.** The Home search field adapts to the available space, and menus can open in the direction with more room.
- **Tidier note actions and Vault shortcuts.** Caption, tag and attachment buttons stay close together, while the Home Vault shortcuts share one compact capsule with a single lock indicator. The pin symbol in Module Settings and Private Vault is smaller, without shrinking its tap area.

## v2.12.5

- **A clearer reading card for notes.** The main text is slightly larger and sits on a softly contrasting card with corners that match the details panel.
- **Caption, tags and attachments stay in order.** Filled sections each get their own row; buttons for empty sections sit together underneath.
- **A quieter caption.** Existing captions have a subtle side rule and a small edit icon instead of a heading and an extra text button.
- **Remove a module where you find it.** Remove installed modules from their preview or use the red − in Explore. Add with +; the card keeps its height and fills with the module’s color while it works.
- **Pin and arrange without losing your place.** Pin controls are more compact in Module Settings and Private Vault. Pinning or unpinning in Module Settings no longer makes the list jump.
- **Private Vault shortcuts at a glance.** Home shortcuts are colored squares with a small heart and a lock that shows whether the vault is open.
- **Coming soon: My Device.** Preview the planned module for phone model, Android version, battery level and storage information.

## v2.12.4

- **Find older notes by month.** After Today, Yesterday and Last 7 days, the home timeline groups notes by month in your chosen Persian or Gregorian calendar.
- **Log expenses faster and spot repeat entries.** Pick a recent category when adding a payment. The monthly breakdown highlights the biggest spending increase and shows what is left in each category budget.
- **Manage loans from each person’s account.** Record payments and receipts, see what has already come back, and set reminders there. Open dated balances appear privately in Plan.
- **See your next six months of instalments.** Check what is still due each month and spot the month with the most to pay.
- **Language and Home layout stay in sync.** Settings changed after opening a file from another Android app now appear when you return to Nex.
- **Private tools and modules on Home.** Pin and arrange Vault shortcuts from Private Vault. Their cards lead your pinned row, and module previews put local details and upcoming actions one tap away.
- **Clearer Daily Nudge notifications.** See the actual reminders and times first, with a useful fresh recap alongside them when available.
- **Keep your selections near card corners.** A wider touch buffer keeps taps just outside a selected card from clearing your selection in both List and Grid. The Home layout panel no longer flashes gray when you tap an option.
- **A compact module shelf.** Open My details for local counts and progress. Arrange your shelf and Home shortcuts independently in Module settings.

## v2.12.3

- **Selection is harder to clear by accident.** Taps just outside a selected card no longer clear your selection.
- **Copy a Markdown block in one tap.** The copy icon keeps line breaks and indentation. Plain-text blocks follow their own language; code stays left to right.
- **A smaller Home layout panel.** Five shortcuts show your current choices and open only the controls you need. Open it from your profile menu; the separate shortcut rows are gone. Changes appear on Home as you make them.
- **The tag row is just for filtering.** Switch between list and grid from the Home profile menu.
- **Markdown footnotes stay readable.** Expanding a note or Markdown file with footnotes no longer blanks the preview.
- **A subtler Smart Recap refresh.** The Android widget uses a smaller refresh icon opposite the Nex logo, including on widgets already placed on the Home screen.
- **Track and manage habits in one place.** Habits now has three tabs — Today, Insights, and Manage. Search, filter by tags, pin, sort, or arrange habits by hand; add a daily note and photo; see your two-week rhythm, consistency, and badges; celebrate a full day; share a summary or export check-ins as CSV or JSON; and set up to three reminder times with your own message.
- **Follow installments by purchase.** See each purchase’s progress and record an installment from the list. Undo a payment entry or correct it without losing its history, and open the purchases linked to a statement.
- **The one-cell Capture widget stays visible.** Its plus is readable again on the Android home screen and follows the current theme.

## v2.12.2

- **Create independent notebooks.** Create separate notebooks from any of 36 templates in Modules → Notebooks, pin favourites, search across entries, and jump from Today’s Desk (today, overdue, and upcoming) or reminder notifications straight into the exact entry.
- **Keep notebook deadlines and photos together.** Set separate reminders for fitting and delivery, track stages and locations across dedicated notebook views, and verify missing notebook photos on complete backup restores.
- **Clearer Home layout controls.** The display, card size and grouping shortcuts now have distinct rows and a tinted selection that slides to the next icon.
- **Capture or check today’s Plan from Android Home.** Choose a second shortcut for the compact Capture widget or widen it for text, voice, photo, and checklist. Today in Plan shows the next items with times and types, with an option to show their titles.
- **Read in Nex from the link card.** The compact reading shortcut is distinct from opening the website.
- **Swipe the Plan calendar.** Move between months or weeks inside the calendar card. Active Home layout shortcuts use the theme accent; Settings remains in the dock.

## v2.12.1

- **A clearer Plan calendar.** Follow the day’s agenda along a time rail and see the selected week at a glance. Month and day changes move in the direction of travel. The bottom menu opens Recurring, Scheduled, and the add-recurring form.
- **Find what you need from Home.** The dock puts Settings and Library on one side of Capture, and Plan and Modules on the other. Tap your profile photo for Private vault and live layout shortcuts. The Nex logo no longer shows a background flash when tapped.
- **Know when note swipes work.** Gestures and menus now explains that note swipes work only in List view.
- **See what’s coming.** Meditation and light exercise appear in Coming Soon.

## v2.12.0

- **See everything scheduled in one Plan calendar.** Open Plan from Home to browse recurring items (with moves, snoozes, skips, and distinct advance alerts), scheduled notes, one-time and repeating note reminders, Archive return dates, and optional Daily Nudge markers together in one week or month calendar. Filter by type and tap any entry to open the item or its controls without triggering its action.
- **Keep the theme steady as pages move.** The background pattern stays in place when you open a page, go back, or swipe to return.
- **Follow feeds faster and keep them in backups.** Paste a site’s homepage to discover its RSS or Atom feed automatically, pull down or tap Refresh to update all feeds at once, open articles in your browser without saving, and keep your subscriptions in Complete Backups. Related-note suggestions ignore common short stop words and match Persian ZWNJ and space spellings cleanly.
- **Keep link capture, reading, and saved filters reliable.** Ordinary dotted text like version numbers or filenames stays a plain note when pasted, reader mode preserves line breaks in multi-paragraph quotes and shows refresh progress, saved filter menus stay within reach, and starter tags appear in Persian inside the filter sheet.
- **Pair Android devices for text sync.** Open Device sync beta in Settings to pair using an HTTPS server and a one-use code. Changes to tags no longer undo text edits or tag renames from another phone. Removed notes stay deleted when an older device reconnects.
- **Keep captured links and reminders together.** Link capture finishes as one note when the composer is removed. You can discard a duplicate Android share, and Nex explains how to keep a new caption.
- **Read cleaner articles and feed titles.** Reader mode keeps real line breaks and article headings. Following accepts HTTPS feed addresses and keeps a single subscription when the same address is added again.
- **See all recurring items in Plan.** The Recurring list opens with overdue and paused items visible.
- **Menus open from their buttons.** The Home avatar menu reveals downward and More in note details reveals upward.
- **Find your way from Home.** Open Plan for the calendar, recurring items and scheduled notes. Modules and Tools have their own places in the dock. Tap your profile photo for Settings and live shortcuts for the note layout.
- **Follow feeds and save articles.** Open Following in Library to check your RSS and Atom feeds, save links in one tap, and find related notes while reading.
- **Paste an address to save a link.** Paste into an empty note from your keyboard or the edit menu and Nex opens it in Link mode.
- **See link previews and AI summaries.** Previews are on by default unless you turned them off. If you enabled AI summaries, Nex can show one separately from the website’s description.
- **Keep offline reading copies in step with your library.** Permanently deleting a note or replacing your library removes its old offline copies. If a refresh cannot save the new copy, you can keep reading the previous one. Screen readers can navigate article headings.
- **Discard a duplicate link draft.** Close the capture sheet without saving another copy and keep the original note.
- **Find unavailable tags in saved views.** Remove the affected filter from your current search while keeping the other criteria.
- **See what has been overdue longest.** Home & Care labels the oldest overdue item clearly.

## v2.11.1

- **Keep your profile photo in reach.** The smaller card in Settings shows your profile at a glance. Scroll down and your photo stays in the top bar.
- **Read saved articles in Nex and keep offline copies.** Open any saved link in a clean, distraction-free reading view with clear headings and comfortable typography for Persian and English. Save text-only copies to read offline anytime, adjust text size, typeface or line spacing, and remove an offline copy without touching the note or link.
- **Save search and filter combinations as named views.** Save any query with tag, type or date filters (such as Work Links), restore it in one tap against your current library, and rename or delete views anytime without touching your notes.
- **Open a link you already saved.** When capturing or sharing the same link into Nex, you can open the existing note or save another copy.
- **Choose whether to load link previews.** Turn on Online link previews in Security and privacy to fetch titles and pictures after saving.
- **Smoother card resizing and typing.** Changing card size takes less work, and long text fields respond more quickly as you type.
- **Keep your place in the timeline.** Notes move into place as you switch between list and grid, resize cards or group by time, kind or tag.
- **Pick up a monthly statement where you left off.** My Installments lets you continue the draft or start with an empty form.
- **See how many Home & Care pages are overdue.** A page with several overdue dates counts once. Hidden dates stay out of the count.
- **Keep an unchanged note in place.** Opening and saving an older note without editing preserves its date.
- **Read Beauty visit history in order.** Cancelled and missed appointments stay visible. The latest visit and visit numbers use the remaining records.

## v2.11.0

- **Back up to Google Drive on Android.** Save an encrypted copy through the Android file picker. Keep your recovery code safe so you can restore the backup on another phone.
- **Encrypt automatic backup copies.** Nex encrypts the entire automatic backup copy, not just its settings and keys.
- **Keep the selected note in view.** The hold menu makes room above or below the note. When you close it, the note slides back into place.

## v2.10.1

- **Keep your reminder choices after a permission denial.** Grant notifications and try again from the same picker.
- **Review a permanent deletion before it takes effect.** Leaving Trash while Undo is available keeps the note in Trash.
- **Cheque plans keep their reminder time.** See the same installment amounts in plans and tracking, and get a warning when a cheque or plan has no future reminder.
- **Medicine rejects mistyped price separators.** A price like 1,23 asks for a correction before it is saved.
- **Clear Timeline search without leaving it.** Recent searches come from submitting a search or opening a result.
- **Find Vault items across Persian and Arabic spelling.** The Vault finds both forms of ی and ک.
- **Cards move smoothly after a deletion.** In both grid and list views, neighbouring cards settle into place cleanly, and Undo restores them without a jump.
- **Keep the selected note clear.** Its hold menu gently dims and blurs the rest of the timeline without obscuring the note.
- **Tap the Nex logo to return to the top.** The usual logo animation still plays while your notes scroll up.
- **Settings are easier to find.** See your profile and writing portrait at the top, open AI settings directly below, and search from the bottom while you scroll.
- **Menus open and close smoothly.** The note hold menu and More actions now ease in and out, respecting reduced motion.
- **See badges clearly on large media cards.** Attachment, urgent and reminder icons now stay readable over photos and videos.
- **Add attachments to voice notes.** Keep photos, files or extra clips alongside the original recording.
- **Pinch in the notes list.** Pinching the greeting, Recap or tools no longer folds the notes below.
- **Find audio transcription in Nex AI.** The hint below a recording points to the right action and only appears when transcription is available.
- **Go Home without scrolling modules.** Swiping up from the Android gesture area leaves the module at the same scroll position.

## v2.10.0

- **Plan salon visits and follow-ups.** See upcoming appointments, overdue follow-ups and cancelled visits. Start the next visit from a client’s history with the previous service details. Keep before-and-after photos together and use Nex’s camera or gallery.
- **Track orders from intake to delivery.** View staged orders on a board. Log a payment or project cost from the editor, and copy or share a receipt. Amounts stay hidden in the receipt when you’ve hidden them in the app.
- **Plan sessions and track course progress.** See overdue and upcoming sessions in one schedule, track homework and progress, and book the next session without losing the link to an older course.
- **Keep home maintenance on schedule.** Set a routine for appliances and home maintenance. Mark work done to keep a history and set the next due date. Keep photos, warranty documents and service contacts with the record.
- **See your journals by day, week or month.** Track mood and energy, browse the calendar, and find pages across journals by tag or text. Copy or share a weekly or monthly review.
- **Pick up where you stopped reading.** See reading progress on your bookshelf and move the bookmark without opening the editor. Save covers, ratings and wishlist books, and copy excerpts together.
- **Customize notebooks and find actions faster.** Adjust the fields on custom notebooks and use menus that match the rest of Nex. Word suggestions are available again in ordinary notebook text fields without turning on keyboard learning.
- **Keep the previous reminder if a change fails.** Nex keeps the previous saved reminder if it can’t schedule its replacement, and tells you when scheduling fails.
- **Start an installment purchase from scratch.** If a draft comes back when you add a purchase, choose Start fresh to clear it after confirming. Saved purchases are not affected.

## v2.9.17

- **Six notebooks, easier to browse.** Each notebook highlights what matters: the next appointment, orders with a balance, upcoming sessions, overdue pages, or the book you’re reading. Drag to rearrange notebooks, use clearer status filters, and open Archive from a labeled button.
- **Client history is easier to follow.** See numbered visits, the last completed visit and the next appointment. Editing a visit is clearly separate from starting a new one with the same details. Import and export the client list from its menu.
- **Order payments are clearer.** See payment status in the Order Intake list and jump from the payment summary to its fields. Tailoring and confectionery orders show the agreed amount, deposit and balance, with more room for amounts on narrow screens and at larger text sizes. Orders with a known total and no payments count as outstanding.
- **Saved pages are easier to recognize and edit.** Titles, buttons and empty states use the language of each notebook, and feedback is clearer when saving, archiving or restoring a page.
- **Journal pages keep both Morning and Evening entries.** In “Five Minutes with Myself”, you can write in both halves and save them together, even on a new page.
- **Tailoring checks the delivery date even without a fitting.** A delivery date before the measuring day is now flagged, whether or not a fitting date is filled in.
- **Notebook histories keep older visits.** A visit saved with a client name but no client id now appears in that client's history when the name belongs to one client. Beauty row notes and recaps also keep customers with the same name separate. A cancelled visit or no-show no longer counts as the next appointment or as a due date, and a book marked read is not counted as still being read. Gratitude entries preview the first thing you noted rather than the extra notes.
- **Order rows keep their due date.** An order with a stage now shows its due date beside the stage, with the date first.
- **Installment payments start with the amount you can match.** A pending payment no longer makes the default amount exceed the balance. When it holds the whole balance, the sheet starts empty and says why, and the payment can still be saved as needing matching. The detail action pays the earliest open row, cancelled rows no longer show a bare zero, and a day heading sums what was paid or reduced.
- **Installment summaries follow a reschedule.** The due date beside a record uses the moved date and skips cancelled installments. A second reschedule compares against it.

## v2.9.16

- **Notebook counts refresh when you return.** The landing page shows the latest page and client counts after you save a visit or import clients.
- **Installment filters and payment labels are clearer.** Status and month apply to the same installment, and a purchase no longer appears in both the schedule and Other records. Purchase details show confirmed payments separately from reductions and refunds.
- **Deadline notifications follow your privacy setting.** Lock-screen reminders keep the provider and amount private by default. Turn on details to see them for both due dates and payment deadlines.
- **Keyboard edits stay in the right place.** When a keyboard deletes part of a Persian character or emoji and sends more edits in the same batch, Nex removes the whole character and keeps the next edit at the intended position.
- **Linked digits keep their paragraph direction.** Adding a link to Persian digits keeps the surrounding right-to-left layout.
- **Installment dates and reminder settings stay current.** Open screens refresh after midnight or when you return to the app. Rapid reminder changes continue saving after you leave the record, and Nex reports any failed or conflicting change.
- **The note editor stays where you scroll.** Resizing the keyboard preserves your scroll position. Typing or moving the caret brings it into view.

## v2.9.15

- **Notebooks are easier to organize.** Reorder or hide notebooks from the landing page without deleting their pages. Attach photos with Nex’s camera or gallery picker. Date fields and their readable labels follow your selected Persian or Gregorian calendar.
- **Beauty services keeps visits separate.** Find, sort and filter clients and their visit history. Start a new appointment without overwriting the previous visit, and import or export the client list as CSV.
- **My Installments puts the next payment first.** See upcoming payments, filter by service or status and see what was actually paid. Manage custom services and choose rial or toman in Settings without changing stored amounts.
- **Simpler installment entry.** Pick the service from a list, change the installment count with plus and minus, and expand only the schedule row you need. Amounts and dates have more room on narrow screens.
- **Drafts match what you actually changed.** Opening a notebook visit or appointment in the Persian calendar no longer creates a draft on its own. Reopening an existing purchase or statement restores its unfinished edit if the saved record has not changed in the meantime.

## v2.9.14

- **Six new notebooks with 35 templates.** Find Beauty services, Orders & projects, Sessions & learning, Home care, Personal journals and My library under Tools → Add modules. Search and archive pages locally; notebook records are included in Nex backups.
- **Beauty services.** Search the shared client list and see visits in date order, with the last visit and total visit count. Start an editable new visit from a previous one to reuse details like a hair-colour formula, without copying its date, amounts or reminders.
- **My Installments.** Track credit purchases from SnappPay, DigiPay, TorobPay and other providers in one place. Edit schedules, track due dates and payment deadlines separately, record full or partial payments, and manage monthly statements with Nex’s existing calendar and reminders. Invalid dates are rejected, and cancelled installments no longer appear as upcoming. Nex records payments but does not make them.
- **Improvements to existing tools.** Track equipment loans, record service dates and costs in Warranties, add one-time occasions, and use the new daily-plan checklist template. Blank days are easier to spot in the Habits calendar.

## v2.9.13

- **Notes and checklists close cleanly.** Opening text saved with older line endings no longer creates a false unsaved-changes prompt. Abandoned photo drafts leave fewer temporary files.
- **Reminders stay available.** Opening a note keeps its snooze, and releasing a scheduled note keeps both the arrival notification and the text extracted from older notes.
- **The trash respects sync.** Permanent deletion waits for the server to acknowledge synced deletions, and failed restores stay visible in the trash.
- **Money fields preserve pasted amounts.** Invalid signs and extra decimals stay visible for correction. Cheque reminders use the cheque’s currency unit and the selected calendar.
- **Search and media details are clearer.** Date filters stop at the end of the selected day, and video posters and caption actions are easier to read.

## v2.9.12

- **YouTube playback in link details.** On Android, play supported YouTube videos and Shorts in Nex, or open the original link in YouTube.

- **Smart Recap stays visible.** The app and Android widget keep the last successful recap while it refreshes or if the update fails. Expired summaries are labelled “Previous recap”.

- **Stable alignment when formatting notes.** Persian and English text keeps its direction when you use bold, italics, links or other formatting. The preview also preserves the space after formatted text.

- **Editor fixes from 2.9.11.** Nex handles invisible direction markers in pasted text more accurately and keeps multi-part emoji intact when shortening text and code previews.

- **More useful Home tips.** Tips respect search and dismissal cooldowns, and loading older notes does not count as writing new ones. Updated guidance covers capture shortcuts, Grid and backups, with new tips for the recap widget, Night previews and Undo.

## v2.9.11

- **Every palette in Light, Dark and Night.** Night uses a true-black page with palette-specific cards and accents. Preview all three appearances in the theme gallery before choosing a palette.

- **Clearer AI connection feedback.** A green confirmation and a brief sweep around the screen show when the model responds successfully.

- **More precise taps in Persian text.** Tap after the last emoji to place the cursor at the end of the line. A single tap just outside selected text clears the selection.

- **More reliable text editing.** Drafts stay available for retry after a temporary storage error. The editor preserves active keyboard composition when normalizing line breaks.

- **More accurate text previews.** Italic and strikethrough render on their own. Quoting a selection that ends at the start of the next paragraph leaves that paragraph alone.

- **Steadier quick capture.** The text box stays the same size when switching between Note, Checklist, Link and Code. Code language can be adjusted when editing the saved snippet.

## v2.9.10

- **Undo and redo on phones.** Use the buttons in the note editor to step back through edits and restore them. Undo, redo and select-all also work with a Persian hardware keyboard.

- **Word-by-word navigation.** Ctrl+Arrow (Alt+Arrow on Mac) follows the direction of the arrow in mixed Persian and English text.

- **More reliable drafts.** Saved notes and edits you have reverted no longer come back as old drafts.

- **Safer Markdown and text imports.** Code and arithmetic keep their symbols when formatting is removed. Paste and text import recognise more kinds of line breaks, and large imports keep the final letter or emoji intact.

- **Consistent text direction.** Lines of numbers or punctuation follow nearby text in previews and the editor. Family Fund rules and reasons support separate directions for each paragraph.

- **Quick capture paste.** A new icon distinguishes Paste from the Send arrow.

- **Habit calendar.** Checking in or undoing a check-in in an earlier month keeps that month open.

## v2.9.9

- **Reliable deletion in mixed-language text.** Backspace and Delete keep Persian letters with diacritics and multi-part emoji intact, including flags.

- **Safer multi-paragraph editing.** Formatting a selection across paragraphs preserves the selected text and any text around it.

- **Compact formatting menu.** The menu fits its labels and scrolls above the keyboard.

- **One caret when switching fields.** Only the active field shows a caret on phones. On desktop, the caret stays visible while text is selected.

- **Persian text navigation.** When the caret reaches either edge of a note, pressing the arrow toward that edge keeps it in place.

- **Keep the caret in view.** Long text fields scroll just enough to show the caret when you open a draft, type, paste, or move with the arrow keys.

- **Live capture feedback.** The checklist count and link preview update as you type, and Send indicates how your text will be saved.

- **Reliable scheduled capture.** The capture sheet locks while scheduling and closes once the note is scheduled, preventing duplicate entries.

- **Checklist draft recovery.** Recent checklist edits are saved even if the editor closes immediately.

## v2.9.8

- **Prompt Studio templates.** Add optional fields, numbers and choices with the visual editor. Reuse saved values and share filled prompts.

- **Prompt Studio editing and library.** Use focus mode, find and replace text with one-step undo, and organise prompts with tags and sorting.

- **Prompt lab.** Compare two saved revisions and record a pasted answer and your verdict against the tested version.

- **Vault backup recovery.** Restore a vault backup even when the current vault data is unreadable. If a full restore is interrupted, Nex can recover the vault and its draft from before the restore.

- **Tag syncing after a connection drop.** Tags whose changes have yet to reach the server stay queued for the next sync attempt.

- **Easier text selection and formatting.** Selection handles sit below the text, a regular tap returns to the caret, and the formatting menu stays reachable above the keyboard.

- **Last-viewed card highlight.** The outline clears when you leave Nex and stays cleared when you come back.

## v2.9.7

- **Placeholders that sit on the line you type on.** Hints in every field — the capture sheet first among them — now share the first line's baseline and side, including a left-to-right field inside a Persian interface.

- **Selection handles that follow the text.** In a Persian note the start handle is on the right and the end handle on the left, both on the line they select and with a full-size touch target. Dragging extends the selection correctly through Persian, English and mixed paragraphs.

- **A calmer selection toolbar.** Cut, Copy, Paste and Select all are icons that never scroll sideways, formatting has a tidy overflow menu, and the toolbar follows the interface's direction in every Nex theme.

- **Only the commands that apply.** Paste appears only when the clipboard holds words, Select all disappears once everything is selected, and formatting is offered only over a real selection.

- **Menus that lift off the page.** Every floating menu — a note's hold menu, the item sheet's More actions, a link's context menu and a page's ⋮ menu — now shares one raised, outlined surface over a quiet scrim, with a soft shadow and a short fade in and out.

- **One caret, in the field you are typing in.** Moving between fields — in Prompt Studio or any other form — puts the previous field's caret, handles and toolbar away instead of leaving every editor blinking at once.

- **The right keyboard for every field.** One-line titles and names offer Done instead of Enter, multi-line editors keep Enter for a line break, and number, date, link and email fields ask for the keys they need.


- **Converter: exact age between two dates.** The days-between sheet now also reads the span as years, months and days, counted in the calendar the dates are in — a Persian birthdate reads a Persian age, the way forms and school enrolment ask for it. One day no longer says "1 days", and the two ends of the sum are labelled From and To.

- **Converter: the comma reads as a decimal separator.** Typing 2,5 now means two and a half — the key a Persian or Arabic keyboard puts where an English one has the point — wherever it is not plainly the grouping form 1,234, which still reads as one number. Reading "2,5" as 25 was a silent tenfold error.

- **Converter: honest messages and a colour of its own.** A well-formed date outside the years this module covers (1900 to 2100) now says so, instead of being told it was mistyped; a units answer shows what one of the other unit is worth; the hero wears the module's own teal like every other module; Done puts the keyboard away; a screen reader hears what the hero is; and a kept conversion can be put back from its row's menu ("Show again").

- **Security toolbox account checklists.** Review the recovery number and SIM for each account. Progress counts only the checks that apply.

- **Security toolbox incident guide.** Find the steps to take if you suspect someone has taken over your mobile number.

- **Security toolbox text conversion.** See the UTF-8 byte count as you type. Conversion is disabled when the input exceeds the limit.

## v2.9.6

- **Smoother text selection.** Select text in Persian and English, with clearer highlights and handles that can move across paragraphs.
- **Formatting from the selection menu.** Formatting now lives beside Cut, Copy and Paste in the selection menu. Formatting a note supports Undo and Redo.
- **A clearer writing surface.** Notes have a distinct writing surface, and the editor does less layout work on long notes.
- **Birthdays & occasions, kept sharper.** Find a date by name — or by the note the gift ideas live in — with search in the bar; Persian letters are folded, so the Arabic yeh finds the Persian one. Saving a name that already keeps the same day asks once before the date is kept twice. The kind's colours are deepened wherever white words sit on them, so every card, calendar band and «today» pill reads clearly in daylight; a row and the hero now each read as one line to a screen reader. Two more reminder lead times — two weeks and 30 days before — join the choices, and a reminder kept at one of them shows its choice. A remembrance's name never goes on the home tile: the next date that may be named leads it, and one neutral line when every date is a remembrance.

## v2.9.5

- **Independent paragraph direction.** Persian and English paragraphs now keep their own alignment while writing or editing notes, checklists, AI chat and multiline module fields. Moving the caret or selecting across paragraphs no longer flips the entire field.

- **More reliable text editing.** Improved selection and caret tracking, formatting of selected text, undo/redo, paragraph splitting and joining, and pasted multiline text. The formatting toolbar supports bold, italic, monospace, strikethrough, quotes, links and clearing formatting.

- **Unified multiline input.** Fields retain their labels, hints, validation and character limits. Switching capture types preserves text; code capture retains syntax highlighting, indentation and bracket pairing. Private vault clipboard and keyboard privacy policies remain in place.

- **Vehicle maintenance: insurance and inspections.** Upcoming and overdue dates appear in the overview, even without service rules. Renew dates by one year with one tap; existing reminders follow the new date.

- **Vehicle maintenance: fuel and service costs.** See monthly fuel use, quota progress and cost per litre, including rates without quotas. Duplicate rate names and future fuel entries are rejected, edited example rates lose their marker, and unsaved rate changes are protected. Service costs default to tomans, with exact rial/toman switching.

- **Reliability and compatibility.** Fixed a date-dependent Expenses regression test, expanded editor and maintenance test coverage, and resolved Android release-build SDK and JVM compatibility issues.

## v2.9.4

- **Unified editor for smoother keyboard switching.** Rebuilt text input around one Flutter-based editor across the app to avoid keyboard closure and reopening when moving between fields, including Prompt Studio, Family Fund and Habits.

- **Improved multilingual editing.** The editor follows the active paragraph's direction and alignment as the cursor moves between Persian and English. Saved notes retain independent paragraph alignment in reading views.

- **Arrows that follow the language.** In a note and every other multi-line field, left and right now move the cursor where the eye moves — in Persian, in English, and inside an English word in a Persian sentence — and Shift selects the same way. Previously the arrows moved through the string, so in Persian they went the wrong way.

- **Arrows stay on their line at a wrap.** At the end of a wrapped line, left and right now cross cleanly to the next line instead of jumping past words, and a selection that covers several lines collapses to the end the arrow points at.

- **Long notes stay light while typing.** The field now reads only the paragraph being written to choose its direction, instead of the whole note on every keystroke and every dragged selection handle.

- **More right-to-left scripts find their direction.** A note opening in Adlam, Yezidi, Phoenician or another right-to-left script outside Persian and Arabic now takes its own direction instead of the interface's.

- **Medicine: today, honestly counted.** The cabinet's Today card counts the doses still open rather than every routine moment, and says when a day is fully logged. Doses logged from a medicine's own page now count everywhere — the card, the quick view and the home screen's dates — not only on the Today page.

- **Medicine: the next dose, at a glance.** Each row of the cabinet names the next dose still ahead, and the Today page marks the moment to act on, without locking the whole page while a write is in flight. "Me" joins the person filter for a household list, the duplicate-name question says what the choice is, a routine naming both weekday and every-N-days rules says which one counts, a long dose history opens on its newest slice, and a Persian line that had stayed English is Persian now.

- **Video and PDF previews no longer go missing.** A preview that was still being read when its card appeared now lands on that card by itself, instead of leaving it blank until the date group was closed and reopened.

- **Cheques: clearer follow-up and Sayad search.** Cheques needing follow-up are shown after overdue and returned items. Enter or search 16-digit Sayad IDs using Persian or Arabic digits, spaces or hyphens.

- **Instalments: clearer progress and cash outlook.** Open the selected instalment from its due date, see payment dates and progress, and keep small instalments or long titles in the cash outlook. The monthly and four-week views also do less repeated work.

- **Cheques: stronger privacy and reliable reminders.** Hidden amounts stay private in the outlook, month view and settlement confirmation. Settlement corrections remain possible; custom reminder intervals are restored and editing one plan updates only its own reminders.

## v2.9.3

- **More reliable keyboard switching.** Improved focus handling when moving between input fields, especially in Prompt Studio and Gold, to prevent unexpected keyboard closure and reopening.

## v2.9.2

- **Home stays smooth while a note is deleted.** A delete leaves the list at once, under its Undo, instead of rereading and rebuilding the whole timeline first. The day's brief is no longer rebuilt on every single write or on settings that have nothing to do with it, so switching between list and grid, and deleting a note, no longer spend their frames on the library's summary.

- **The keyboard stays up between fields, everywhere.** Fields now report directly when Android's own editor holds the keyboard, so moving from one field to the next cannot hide it for a moment; and a field you have left no longer takes the keyboard back from the one you just touched.

- **Better Persian search and warranty archive access.** Find a purchase by product, brand, model, serial number, invoice reference, shop or warranty company, even when Arabic letter variants, half-spaces or Persian digits are used. Matching archived purchases appear separately and can be restored to the active list.

- **More complete warranty details.** Brand, model and category are visible on the purchase page, with one-tap copying of the serial number, warranty card number and invoice reference.

- **Clearer warranty reminders.** Reminders set from the purchase page include the product name and coverage end date; the date picker opens on that date.

- **Warranty usability fixes.** Claim validation clears when text is entered, unnamed calendar entries use the brand when available, and invalid zero-month coverage durations are no longer displayed.

## v2.9.1

- **Fields hand the keyboard to each other.** Tapping from one field to the next — in a form, a dialog, a sheet or the note editor — no longer closes and reopens the keyboard. The field losing focus waits a moment and lets go as soon as the next one is focused, so the page does not jump and the words keep their place.

- **Switching between list and grid is lighter.** The old view that fades out is now kept at a fraction of the screen's resolution instead of a full-resolution copy taken on the frame of the tap, which is where mid-range phones and 120Hz screens felt the switch.

- **Notices stop doing work while they wait.** A notice's countdown is one timer instead of a check ten times a second, and the brief no longer rereads the library on every keystroke of a note: a burst of changes is read once, after it settles.

- **Markdown reads each block in its own direction.** A heading, paragraph, list item, blockquote or table cell now takes its direction from its own words instead of the first letter of the whole document. A Persian paragraph that opens with an English name stays right to left, an English paragraph in the same note stays left to right, a nested list keeps its structure, and code stays left to right.

- **Summaries check faster.** The day's facts are matched against a generated summary without rebuilding the same language rules and patterns for every line.

- **Quit Habits: hookah, and a week that starts where yours does.** Hookah is now a habit you can pick. The five-week view follows Saturday-first weeks in Persian and marks days still to come instead of treating them as silence. An SOS log now keeps the time the urge began, even when you save it later.

- **Quit Habits: help at a glance, and a pattern in the hour.** The module's home offers Help now for the longest run. The 30-day review names the part of the day reports cluster in, finished attempts read as how long they lasted, and the quick view keeps each attempt's own currency.

## v2.9.0

- **Notifications that say each thing once.** A reminder no longer repeats its own title under it, no blank line is left above or below the words, and a module or cycle reminder with more to say opens to all of it instead of one cut line. The buttons under a habit's reminder now use the same words and language as every other reminder.

- **Video from the camera.** Hold the shutter in Nex's camera to record a video with sound, and let go to keep it; a tap still takes a photo. The clock at the top runs while it records, the stop button ends it, and a hold too short to be a video is thrown away instead of leaving a second-long clip — and no stray photo. The attach sheet's “Take a photo” is now **Camera**.

- **Paste where the send button is.** The capture box keeps its whole width for writing, and the primary button turns into Paste when the box is empty and the clipboard holds something worth pasting — an address, in a link box. Pressing it only inserts: nothing is sent for you, and the arrow is back the moment there is something to send.

- **One capture box for every kind.** Moving between a note, a list, a link and code no longer closes and reopens the keyboard or shifts the box while you write. Code keeps its bracket pairs and line indentation — the same editor handles them — so changing the kind costs nothing.

- **The keyboard never covers the field you are typing.** Tapping a field — in Prompt Studio, a long form, a dialog, a sheet or the Android editor — now brings the whole field above the keyboard, not just the caret, so the line being written stays in view. The rule is installed once for the whole app, it does nothing while the keyboard is closed, and it respects "remove animations".

- **The greeting keeps up with the hour.** The line above your notes now belongs to the day and the part of the day it was written for, so last night's phrase no longer greets you in the morning. The app's own greeting appears at once while a fresh one is written, and it is replaced without a jump when you come back to the app, cross noon, evening or midnight, or change the interface language. A phrase about the wrong time of day is never shown.

- **The brief and the daily nudge read the day the same way.** One reading of the library now feeds both, so a reminder later today is a plan and is never called finished or missed — at 10:30, reminders for 11:20 and 11:46 are still ahead of you — and an item whose early window is open says so without pretending it is due. Overdue, due now, open early and merely upcoming are four different things, and each is named as itself. The model is given these facts and cannot overwrite them: a summary that contradicts them, or that arrives after the notes have changed, is dropped instead of shown.

- **A recurring item cannot be finished in advance.** After you mark an occurrence done, the next one waits: its tick opens a set time before it falls due — a few minutes for an hourly item, three hours for a daily one, a day for a weekly, three days for a monthly and a week for a yearly — and the card says when. You can set that window for each item, including "only when it is due". Ticking one off ahead of time keeps the schedule where it was, and the history now shows both when it was done and which occurrence it answered. A paused item no longer looks like it can be done.

- **Full-size photos from the camera that can also record.** Holding the shutter for a video no longer costs your photographs their resolution: stills are taken at the sensor's full size in every camera panel, and a clip is kept inside the attachment limit by its bitrate instead of by making the pictures smaller. The camera's ⋮ menu also offers **Photos and videos**, so a photo or video you already have can be chosen without leaving the panel — and a recording too large to keep says so rather than disappearing.

- **An out-of-date summary is not shown.** A brief written before something fell due is no longer left on the card, the home-screen widget or the notification as if it still described your library. The app notices that moment by itself — nothing has to be edited — shows its own factual lines in the meantime, and asks for a fresh summary. Related notes behind a summary are also found by their tags and by the same word written two ways, not only by an identical spelling.

- **Nothing due this month is skipped by the nudge.** The daily nudge is planned a month ahead, and every reminder inside those weeks is now weighed instead of only the few nearest — a note due on the last planned day is no longer crowded out by busier ones before it.

## v2.8.22

- **Media picks only photos and videos.** The Media button now opens the phone's own gallery picker, the way a chat app does, so several photos and videos can be chosen together. A PDF, a ZIP or a recording offered by an older picker is refused with a message instead of appearing as an empty picture, and File still takes any file. A file an earlier version stored as a photo now opens as what it really is.
- **A steadier home screen.** Opening or closing the keyboard no longer redraws the note list, and each note's preview is prepared once instead of on every rebuild — so searching, switching layouts and scrolling stay smoother.

## v2.8.21

- **Pick photos and videos together.** Open Media from the capture sheet to choose both from your gallery.
- **Deletes made in a row undo together.** One notice counts the notes and one Undo brings them all back.
- **Find in code reaches the line.** Long snippets search after a brief pause in typing. Choosing a result brings the matching text into view, even in folded code.
- **Media filters include videos.** Search and the home-screen widget group photos and videos under Media. Older videos arriving from sync are recognised as videos.

## v2.8.20

- **Photos and videos in Media.** Videos, including ones already saved in Nex, sit with photos in the home filter and the Media shelf.
- **Important notices keep their turn.** Errors and Undo actions wait in the queue. Consecutive set-aside actions can be undone together.
- **A more capable code editor.** Paste to detect a language, edit with automatic indentation and bracket pairs, and expand long snippets when needed. Find text inside a snippet, show line numbers or scroll long lines sideways. More languages, including TypeScript, Kotlin, Rust and SQL, have syntax colours and their own file extensions.
- **Long HTML opens with a lighter preview.** Nex prepares only the first part for the preview. Expand it to select and copy across paragraphs.
- **Consistent Persian search in Expenses.** The same spelling rules now apply in Expenses and note search.
- **Cycle pauses overdue estimates.** When the expected period range has passed, the calendar waits for the next logged start before showing new period or fertility dates.

## v2.8.19

- **Gold weights read as you meant.** A weight typed with a comma, such as 4,250, is no longer taken as four thousand grams; it is refused, so a decimal comma never prices a piece at a thousand times its weight. Money fields still accept grouped thousands.
- **A family fund never goes missing.** A fund saved with a date in the middle of a month — from an earlier version, a backup or another phone — opens as usual, with its months read onto their first day, instead of disappearing from the list.
- **"Same again" leaves the original alone.** In Expenses, "Same again" on a payment you had started to edit no longer leaves those edits behind as an unfinished draft on the original.
- **Splits and saved cards, steadier.** Removing yourself from a split hands "me" to the next person, so transfers can still be recorded as loans; and saving a second detail for someone keeps the card or IBAN you saved for them before.
- **Smaller fixes.** Code notes keep everything written after the language when you edit them; Pause's sounds come back with "Again" if they failed to load; a rest day this week no longer hides a missed week in a weekly habit; the cycle chart ignores a start logged in the future; and a review that restarts in Word by Word forgets earlier skips.

## v2.8.18

- **Asset allocation.** See how your holdings' value is split, filter by asset type, and view gold weights in grams and mithqal.
- **Asset prices.** See when each price was recorded, enter a fresh quote from the book, or record one for a coin or currency you plan to buy. Future-dated quotes are flagged in the history.
- **Saved parking places.** Browse, star or forget any saved place. Favourites keep their stars when you park there again.
- **Parking reminders and search.** Reminders reopen with the time you chose, and closing a parking session clears its alert. Search matches Persian and Arabic spellings.

## v2.8.17

- **Word by Word.** Review a single deck, set a daily goal, and share words as text. Nex remembers how you practise and brings skipped cards back later in the session. Persian search handles alternate spellings and half-spaces.
- **Expenses by day and month.** See daily and monthly totals, view six months of spending, and jump to any month from the year picker.
- **Easier budgets and payments.** Copy last month's budgets with Undo, repeat a payment, and rename your own categories. Switching between tomans and rials preserves the amount.

## v2.8.16

- **Smoother saves on Home.** The list and grid stay steadier when you add a note, edit it, or save a photo.
- **Faster search suggestions.** When a search finds no results, Nex can suggest a similar note with less waiting, even with long notes.
- **Photo tools stay visible.** Rotate, Flip, Draw and Reset fit on narrow screens in Persian and English.

## v2.8.15

- **Faster timeline groups.** Open and close date, note-type and tag groups more smoothly in both the list and the grid.

- **Editable splits in Lent & Borrowed.** Correct a saved split and its expenses, and see which settlement transfers are already recorded. Search for a person, start a record from their page, see balances per currency, or draft a message asking where to pay.

## v2.8.14

- **Cycle calendar and logging.** Log today’s flow in one tap, see estimates in upcoming months and correct past periods without losing the edit if dates overlap.
- **Clearer Cycle reports.** See the last period’s start, the next expected period and recent cycle lengths. Invalid temperature entries are flagged before saving.
- **Rest days for habits.** Take a day or a longer break without breaking your streak. Rest days stay out of completion rates, and reminders resume after the break.
- **Clearer habit progress.** See how often you kept a habit over 7, 30 and 90 days. The editor also includes ideas for daily prayers, Quran reading and weekly charity.
- **Pause at your pace.** Choose a short, standard or long breathing session. Pause holds the session when sound is interrupted, and screen readers announce breath changes.
- **Smoother timeline groups.** Date, note-type and tag groups open and close faster in the list and grid.
- **A compact note actions menu.** More actions opens above its button, keeping the note visible. Tap outside to close the menu.
- **Consistent caption labels.** The hold menu and its settings now use “Caption”, matching note details and AI actions.

## v2.8.13

- **Family fund improvements.** Change the monthly share from a chosen month, draw and redraw in one sheet, view member history and overdue contributions, and copy or share a monthly report.
- **Code colours across a whole snippet.** Template literals that span lines and Dart raw strings keep the right colour, so the rest of the file is no longer coloured as if it were part of them.
- **Code notes in the home-screen widget.** The Text and Code filters now match what each card shows, and a long preview never cuts a character in half.
- **Smaller fixes.** A reminder set while writing code is kept if the sheet closes mid-save, trailing blank lines after a fence still read as a snippet, a new PDF opens unzoomed, rapid taps on a recording leave no second player behind, and loading an older Gold quote clears fields that no longer apply.

## v2.8.12

- **Save code as a source file.** Save to device uses the language’s file extension and preserves indentation, blank lines and line endings. The suggested name comes from the title or first non-empty line.
- **Read and edit long snippets.** Multiline comments and strings keep their colours as you scroll. Changing the language updates highlighting immediately, and Back asks before discarding edits.
- **Lighter photo grids.** Multi-photo cards load smaller previews for each cell, reducing memory use when browsing a gallery.

## v2.8.11

- **App updates.** New releases are available in the main Nex GitHub repository. Existing installations can update to this version as usual.
- **Simpler code capture and reading.** Code comes last in the capture menu. Long snippets wrap and scroll continuously in the reading sheet.

## v2.8.10

- **HTML colours and smoother code opening.** HTML has distinct syntax colours in light and dark themes. Syntax colouring works while editing code and follows the opening animation in the reading sheet.
- **File and site icons.** File cards show more specific format marks, common sites have their own icons, and each code language has a distinct mark.
- **Pan a zoomed PDF.** Dragging inside a zoomed PDF now moves the page without scrolling or dismissing note details.
- **Easier code editing.** Code capture and editing share a language palette, optional language hints and indentation tools. Snippets have a code icon, long source can wrap or page, and you can ask the assistant about the code with its indentation intact.
- **Cards that fit their content.** The easier-to-read list fits each preview to its contents. Short notes and filenames sit beside their icons, while photos, videos and PDFs keep their full-size previews.
- **Simpler Gold Check forms.** Gold Check keeps purchase inputs together, puts the estimate below the form, and points out invalid values beside their fields. Sell and melted-gold drafts are checked before you leave.
- **Code has its own shelf.** The By type layout groups code snippets under Code and lets you open them with See all.

## v2.8.9

- **Full-width cards in the large list.** Photos, video previews, PDF pages and link covers fill the card, with text and badges on top. Photos and cover images move with the scroll, just as in the grid.
- **Code in your notes.** Choose **Code** when capturing, paste or type the snippet and pick its language, and it stays exactly as written — fixed-width, left to right, highlighted, with one tap to copy the code itself. Reopen it from **Edit** to change the code or the language. Highlighting includes HTML, CSS and PHP.
- **HTML source previews.** The preview and expanded view show the code from the first line, including after conversion to Markdown.

## v2.8.8

- **Richer large list cards.** See a bigger photo or the first page of a PDF, play recordings beside their captions and transcripts, and tick checklist items from the list. Standard cards give captions their own space, and Show in full reveals longer captions and recording transcripts.
- **Shorter rows in the standard grid.** Brief notes and recordings take up less space. Longer previews, captions and media have room when they need it.
- **File types at a glance.** File cards use distinct icons for PDFs, Markdown, videos, archives, and other common formats.
- **No jump when picking notes.** Cards and date headings stay in place when you start or stop selecting, and the fold arrow stays inside each heading.
- **Faster photo editing.** Large photos open and respond faster when cropping, rotating or flipping. Saved edits appear sooner on the note.
- **Easier typing on Android.** Tap anywhere inside a text field, including by its edges, to start typing.
- **Fresh prompt fields after copying.** After a successful copy, the fields start empty the next time you open the prompt.

## v2.8.7

- **The screen stays still while you pick notes.** The dates card and the tip no longer vanish when you start picking — they stay where they were, dimmed and untouchable like the rest, so the list no longer jumps.
- **Lighter on every return.** Coming back to the app no longer sets every reminder again when nothing changed, a large Word by Word deck is read once instead of several times, and a sync server that is down is retried less and less often instead of every five minutes.

## v2.8.6

- **Picking notes stays on the notes.** While several notes are picked, holding another card picks it too instead of opening its menu, and nothing else on the card or the home screen acts in the middle of the choice — a recording's play button, a link, a checklist, the filters, the pinned tools and the recap wait, dimmed, until you finish.
- **A tidier dates card.** The dates from your tools now fold like the recap: the nearest two, with an arrow to open the rest, and it remembers how you left it. A birthday or an occasion no longer lingers as "17 days late" — it leaves once its day has gone — while a cheque still to settle stays, marked late. A money or health line now says how many items it stands for.
- **Faster with a big library.** Opening a note's details in a library with threads, searching for something that isn't there, emptying Recently deleted and grouping the home screen by kind all do far less work; a backup no longer holds up writing a note while it runs; returning to the app re-arms reminders, the words' review reminder and link pictures with a fraction of the effort; and the dates card re-reads only the tool that changed.
- **Greetings in one piece.** The greeting at the top is no longer cut off with "…" before your name, and a playful opening gets its comma.

## v2.8.5

- **Pinned tools tell you what they hold.** Instead of "open to view", each pinned module now shows its own news: the next cheque and when, where the car is parked and the time left, today's habits, the words waiting, the next dose, this month's spending, the days since you quit. Money tools never show an amount there.
- **A quick look before you open a tool.** Tap a pinned module — or a line in the dates card — and its quick view opens over the home screen: the main fact, a few details and what is coming up in the next month. Open the module itself only when you want to change something.
- **More dates on the home card.** Warranties that are ending, birthdays and occasions, today's habits and the words waiting for review now join cheques, instalments and the car's papers in the dates card. A remembrance stays private there.
- **The assistant can know your tools.** Turn on **Let it see my tools** in the assistant's settings and you can ask "what do I have this week?" — it answers from your notes and your tools together. It is off until you turn it on; money and health tools are given only as a count, never a name or an amount.
- **Medicine no longer floods the dates card.** Doses from earlier days no longer appear as late on the home screen.

## v2.8.4

- **Four more modules.** Ready to add from Tools:
  - **Parking** remembers where you left the car — floor, spot, a landmark — and how long you have paid for, with a reminder before the time runs out.
  - **Medicine** keeps your medicine cabinet: what each is for, when to take it with reminders that keep coming, and when a box expires.
  - **Cheques & instalments** follows the cheques you wrote and received and your instalment plans: what falls due this week and this month, what has been paid, and a reminder before each date. Amounts can be hidden with one tap.
  - **Maintenance** is a service log for your car and the things at home, with what is due next by date or by kilometres. A car also gets its insurance and inspection dates, each with a reminder that follows the date when you renew, and a fuel log against your own monthly quotas.
- **Two new tools: Asset book and Family fund.** The Asset book keeps your gold, coins and currency with your own dated prices and shows what they are worth in tomans, in 18k grams and in dollars, opening covered. The Family fund runs a rotating family loan fund: shares, monthly contributions, draws with their history, loans and instalments, a month report, and alerts for the manager that come back every month.
- **Your tools' dates on the home screen.** What your modules have late or falling due this week — a cheque, an instalment, a car's insurance, a fund's payment day — now appears in one small card above your notes; money and health show only the tool's name. Turn it off in Home layout.
- **Word by Word teaches.** Put words into decks for a book, a course or a trip, and review them three ways: turn the card over, type the answer (spelling slips with ی and ک, half-spaces and capitals are forgiven, and one of the meanings is enough) or pick it from choices. A small daily goal replaces the streak, so a missed day costs nothing, and Progress shows what you have learned and how the week went.
- **Expenses and Price Lens arrive.** Expenses is a household book in tomans or rials: a payment is the amount, a category and today; the Jalali month shows what was spent, what came in and what is left, each category against last month, calm budgets, and rent or a subscription offered on its day to log with one tap. Price Lens compares packs by their real unit price, keeps the prices you record for each product — so a smaller pack at the same price shows up — and turns them into a shopping list. Both hide amounts with one tap.
- **Reminders that tidy up.** A one-time reminder can now remove its note once it is done: choose "Remove the note when done" beside Repeat. Press Done in the notification, or open the note after it rings and close it, and the note goes to Recently deleted — with Undo, which brings it back as an ordinary note.
- **A tip, now and then.** The home screen sometimes shows one short tip about something Nex can do — never on your first day, never at night, and less often if you keep closing them. Turn them off in Home layout.
- **Meet the modules on day one.** The first-run pages now include the modules, and you can add any of them right there.
- **Smoother typing and lighter screens.** Typing in the capture box or a settings field no longer makes the whole app redraw behind it, link cards and the vault list do less work as they update, and profile photos and previews are loaded at the size they are shown, using less memory.
- **Tags beside reminders.** In the grid, a note with a reminder shows its tag colours again, next to the reminder.
- **Split a shared cost.** Lent & Borrowed now has Splits for a trip or a shared month: add who's in and each cost — divided equally, by shares or by exact amounts — and see everyone's balance and the fewest payments that settle it. Shares come out in whole tomans, and your own payment becomes a loan record with one tap.
- **A book of cards and IBANs.** Save a person's card number or IBAN once: it's checked offline, the bank is named from the card's first digits, it copies in one tap, and the reminder message to that person can carry it.
- **Links stay where they were.** An older link whose title or picture is filled in later no longer jumps to the top of your notes; it keeps its place.
- **Steady site icons.** A site whose icon is animated no longer makes its mark on the card flicker; it shows a still icon.

## v2.8.3

- **Links that show what they point at.** A link's card now shows the page's own picture and the site's icon, and a YouTube link its thumbnail and title. Pictures come straight from the site, are kept on your phone, and are fetched once later for links saved earlier or while offline.
- **Links that make sense even offline.** Without a connection, or for a site that is out of reach, a link still shows the site's name and colour, what it is — a video, a post, an article, a repository, a place — and the title its address spells out, instead of a bare address. A video gets a small screen with Play on it.
- **Arrange your tools and modules.** A new Arrange page, from Tools or Modules, puts a pin beside every tool, lets you drag what's on your home screen into the order you like, and sets the order of your modules on the Tools page. Pinning moved here from Home layout, which now keeps to the home screen's own pieces.
- **A friendlier Modules page.** See at a glance how many modules you've added, narrow the list to money, health and habits, everyday, or security and work, and add or open a module straight from its card.
- **Tell us which module you want.** Modules that are still to come have an "I want this" button, with an offer to tell the developer in a ready-written message.

## v2.8.2

- **Photos that fill their tile.** In the grid, a photo now covers its whole tile, with its caption over it, and drifts gently as you scroll — a tall picture is seen whole, a little at a time.
- **Several photos at a glance.** A note with more than one photo shows three of them side by side on its tile, and how many more there are.
- **Videos and PDFs you can recognise.** A video's tile shows a frame from it with a play mark; a PDF's shows its first page and how many pages it has.
- **Play voice notes from the card.** A voice note plays right on its card, in the grid and in the list, with its own waveform — once it's playing, tap or drag along it to move through the recording; anywhere else on the card still opens the note. One plays at a time, and it stops when you open something else or leave the app.
- **Tick checklists from the grid.** A checklist's tile shows a ring of how much is done, and a tap on an item ticks it without opening the note.
- **Links with a face.** A link's tile shows the site as a coloured mark with its name, drawn from the address alone — nothing is fetched from the site.
- **Buttons that stay on their own page.** Opening Habits, Warranties or any other module from the home screen and coming back, its "New" button no longer flies into the home screen's + button on the way.
- **Gold Check's tabs switch in place.** Buy, Sell and Melted gold now change without the page leaving and coming back, and what you typed in each is kept as you move between them.
- **Smoother changes of view.** Switching between list and grid, choosing a tag or a filter, folding and opening the recap, and the switches in Prompt Studio, the Converter, the Security toolbox and the Recurring sheet now fade from one view to the next instead of jumping. In Lent & Borrowed, each tab comes back where you left it.
- **A plain recap again.** The recap card is back on the plain card background, without the tinted wash.

## v2.8.1

- **Five modules arrive.** Finished and reviewed, and ready to add from **Tools → Modules**:
  - **Gold Check** estimates buying, selling or melted gold from the weight, purity and rates you enter, shows how much of a price is gold and how much is making, profit and tax, and keeps a receipt to check against the shop's.
  - **Lent & Borrowed** keeps money and things you lent or borrowed, in tomans or rials, with partial returns, a page for each person, a due-day reminder and a polite reminder message to send.
  - **Quit Habits** counts your days free of anything you are quitting, with the money and time kept, your own reason, and **I need help now** for a hard moment.
  - **Prompt Studio** keeps the AI prompts you reuse, with blanks to fill each time, blocks to insert and earlier versions to go back to.
  - **Security toolbox** makes random passwords and passphrases, looks over a suspicious link without opening it, keeps a checklist for each of your accounts and converts text to Base64, URL and Hex — all offline.
- **The kind's edge on list cards, in every look.** The fine outline in each note's colour that 2.7.2 gave list cards was left out in most appearances — every palette and the soft looks — so few people ever saw it. It is now drawn everywhere, as it always was on grid tiles.
- **The new smart summary shows for everyone.** The summary's soft wash of your accent colour and its edge from 2.8.0 were missing in the same appearances, so it looked as it did before. They now show in every look.
- **A tidier summary heading.** When the summary was last updated now sits under its name instead of being squeezed beside the arrow. How many lines are folded away and the arrow that opens them sit together in one small button at the end, so opening and folding move nothing else on the card. Opening it now grows the card in one smooth movement, and the hidden lines come in one after another.
- **A bottom bar that tucks in.** Scrolling down through your notes, the bar now draws in towards **+** and slips away, and **+** gives a small pulse as it takes it in. Scroll back up and the bar opens out again from **+**. A quick flick now hides it just as a slow drag does — before, it often stayed.
- **Smoother scrolling on every theme.** A theme's own look — paper fibre, tilework stars, falling leaves — was drawn stroke by stroke on every frame the list moved, which is why some themes scrolled heavier than plain Nex. It is now drawn once and simply shown, so every theme scrolls as lightly as Nex, on 90 and 120 Hz screens too.
- **A scheduled note stays scheduled.** On a synced device, a note held for later could turn up early with the next sync, or arrive twice. It now stays out of sight until its time, travels with every backup while it waits, and lands under its own day everywhere. Throwing one away moves it to **Recently deleted**, where it can be brought back.
- **Tag changes show everywhere at once.** Renaming, recolouring, merging or deleting a tag now updates the cards, the tag row, the grouped shelves and the home-screen widget straight away, instead of at the next unrelated change. Merged and deleted tags also reach your other devices.
- **A ticked line shows on the card.** Ticking a checklist line in a note's details now shows on its card right away.
- **Imported notes ring on time.** Notes imported from another app's export get their reminders set at once, not after the next start.
- **A note that cannot be scheduled keeps its reminder.** Scheduling a note with attachments is still refused, but the attempt no longer takes its reminder away.
- **One password generator.** Making a password now lives in the Security toolbox, which also makes passphrases; the separate generator under Tools is gone. Like the old one, it keeps the screen out of screenshots and the app switcher while it is open.
- **Reminders without the empty space.** A reminder no longer repeats its note's words under its title: a one-line note is its title alone, and a longer one shows only what comes after the first line — which also removes the blank lines that appeared when the note's language differed from the phone's.
- **A daily nudge worth reading.** Its title now counts what is waiting — "2 overdue · 3 today" — and each item gets its own line, with how many more there are. On a day with nothing due and nothing to bring back it stays silent instead of sending a general line.
- **Tidier photo crop.** The shape choices (Free, 1:1, 4:3…) are even pills with their labels centred, and the chosen one changes smoothly.
- **Card size shown as it looks.** In **Appearance**, the card-size choices are drawn like the view and grouping choices beside them: cards in their kinds' colours, more and slimmer for Compact, fewer and fuller for Easier to read.
- **The logo in your colour.** On the About page, the x in the Nex logo and "AI" under it take your accent colour.
- **Picking tags moves nothing.** Ticking a tag no longer widens it and pushes the others onto another line: the tick takes the place of its colour dot, and a ticked tag is washed in its own colour.
- **The Untagged shelf keeps up.** Arranged by tag, tagging notes from their details or from the assistant no longer leaves an "Untagged" shelf counting notes that all have tags now.

## v2.8.0

- **A new home screen.** The top of Nex is now one calm header for the day — the date, your greeting, the smart summary and your pinned tools — with your notes starting right under it, so far more of them fit on the first screen.
- **Search that stays put.** The search field has moved into the top bar, beside the Nex mark, and stays there however far you scroll. Tap it from anywhere in the list and the bar gives its whole width to what you type.
- **A smart summary you can act on.** Tap a line Nex wrote about a note — a reminder, an unfinished list, a recent note — and that note opens. The summary now sits on a soft wash of your accent colour, so it is never taken for one of your own notes; folded, it keeps its first two lines and says how many more are tucked away. It no longer folds by itself while you scroll, and a note written over two lines stays one line of the summary.
- **Pinned tools in one row.** Tools and modules pinned to the home screen are now one row of small live tiles that scrolls sideways, instead of a grid that pushed your notes down. Habits and Cycle draw today's progress as a ring round their icon, and you can pin or unpin tools from **Home layout** as well as by holding them.
- **List or grid in one tap.** A switch at the end of the tag row changes between list and grid; the filter button sits at the start of the same row, or inside the search field until you have tags.
- **More room to read.** As you scroll down through your notes, the bottom bar's four buttons step out of the way and **+** stays exactly where it is; scroll back up a little, or reach the top or the end, and they return.
- **Calmer movement.** The greeting settles back as your notes scroll over it, the first notes ease in when Nex opens, and the dock's icons respond under your finger. The day chip now appears only once the tag row is held at the top, and no longer repeats a heading that is already on screen.

## v2.7.2

- **Warranties is here.** A new module for what you bought and who stands behind it: the warranty company, its support number and card number beside the shop, what ends in the next 30 days at the top, a reminder offered while you save, and a service file a repair centre can use. Add it from **Tools → Modules**.
- **List cards get the grid's edge.** A list card is now outlined in a fine line of its kind's colour, the way a grid tile is, so the two layouts draw a note alike.
- **Steady grid tiles.** Selecting a tile no longer shifts its words or drops a line, and a tile shows only whole lines — the last one is no longer cut through the middle.
- **Quicker module saves.** Checking off a habit or saving in any module no longer re-arms every reminder of every module; only the reminders of what you changed are touched. A daily module reminder now keeps its clock time — 9:00 stays 9:00 — when daylight saving or your time zone changes.
- **Safer delete and re-add for modules.** Deleting a habit with everything under it happens all at once, so a crash can no longer leave it half-deleted. A module you add back rings its kept reminders right away instead of after the next restart, and if removing a module with its data fails, it now stays and tells you rather than looking removed.
- **Smooth grid scrolling.** Scrolling the grid no longer rebuilds every tile on screen at every frame; it now scrolls as lightly as the list — or lighter.
- **Captions on tiles, headings only when written.** A text note's caption now shows at the foot of its grid tile, as it does on its list card, and a first line is shown as a bold heading only when it was written as one (with `#`), so a note looks the same in both layouts. The thin line joining a day's list cards is gone, now that each card carries its own colour and edge. In Persian, a note's caption is called «توضیح» everywhere.

## v2.7.1

- **Pinch works on shelves.** Arranged by kind or tag, a pinch now folds every shelf and a spread opens them all, as it does with days. The list also holds still while two fingers are on it, so a pinch no longer scrolls the page away under your fingers.
- **Tidier shelf headings.** The fold arrow sits in the same place on every heading, and in Persian it points the way you read. Opening **See all**, coming back, choosing a filter or another arrangement now fades the list in instead of cutting to it.
- **Older dates in the date picker.** Choosing a year and a month in the Persian calendar now moves the selected day with them, so a date like 27 Bahman 1365 can be set without hunting for the day first.
- **Converter reads dates the way you write them.** Besides 1365/11/27, the date field accepts the day first (27/11/1365) and month names (۲۷ بهمن ۱۳۶۵, 16 Feb 1987), and a number written as ۲/۵ reads as two and a half.
- **Recent keeps only real conversions.** Switching tabs, calendars, categories or charts no longer fills **Recent** with default values; a date or number you type is kept once, even while you are still correcting it.
- **The vault asks for what you set.** With **Fingerprint or biometrics** on, opening a private tool asks for your fingerprint or face alone, as the app lock does; cancelling the prompt is no longer shown as an error.
- **A locked vault leaves nothing open.** When the vault locks — by its timer, by the app lock or after time away — a private photo open full screen and a recording in progress close with it, the privacy cover now covers them too, and decrypted copies of attachments are cleared. A password you copied is wiped when the vault hides, and a password shown in the editor hides itself again after a few seconds.
- **Private attachments always open.** Two attachments added at the very first moment the vault was used could seal one of them under a key that was then replaced, leaving it unreadable. Both now share one key.
- **A quicker, sturdier start.** Opening asks the system less and no longer queues the library's bookkeeping in front of the database, so the timeline is ready sooner. If the library ever fails to open, **Try again** starts clean, and a file that never answers can no longer keep a restart waiting.
- **Lighter in the background.** With the on-device search model installed, going behind another app now releases it, as the assistant's model already was, so the system has less reason to close Nex while you are elsewhere.
- **Lighter, safer attachments.** Picking several photos onto a note no longer loads each one whole into memory, a voice clip recorded onto a note is saved straight into the library — so a save that fails no longer loses the recording — and sharing a photo with no location in it sends the original file.

## v2.7.0

- **Group the home screen by kind or by tag.** Besides time, the home screen can now sort notes onto shelves by what they are — writing, checklists, voice, photos, links, files — or by tag, so a note is found by what you remember about it. Each shelf shows its newest six and how many it holds, **See all** opens the rest, and shelves can be moved up or down. Choose it in the layout menu or under **Settings → Appearance**.
- **Converter.** A new module: dates across the solar, Gregorian and lunar calendars, with the days between two dates and adding or taking away days; units in six categories, Iranian units included; and eight size charts for clothes, shoes and rings. Add it from **Tools → Modules**; it works fully offline.
- **List cards in their kind's colour.** The soft wash the grid tiles carry now sits behind list cards too, so a text, a checklist or a voice note can be told apart at a glance in either layout.
- **Search no longer loses words.** Adding a caption, or an edit arriving from another device, could drop the words read from a note's attached photo or file out of search until the note was edited again. Now nothing is dropped, and the first start after this update repairs notes affected before.
- **Persian tags and kinds in search.** `tag:` finds a tag written with the Arabic ک or ی or with different spacing, and `type:` understands Persian names such as عکس, صوتی or چک‌لیست.
- **A closest match for long notes too.** When nothing matches, "The closest thing you wrote" now compares word by word, so a near miss inside a long note or a voice transcript is offered as well.
- **Steadier search results.** Searching with filters alone lists notes the way the timeline does — pinned first, then by last change — and a stray half-space or quote mark no longer brings up the whole library. Each keystroke also searches once instead of twice.

## v2.6.29

- **No duplicate checklists.** If closing the capture box to save a checklist was interrupted after the list was already saved, trying again used to make a second, identical list. It now finds the one already made.
- **A file that could not be saved says so.** Picking a file whose copy went missing, or saving onto a full phone, used to fail silently. It now says why, with a retry, as photos do.
- **Smoother typing in the capture box.** While you type, Nex no longer reloads the whole timeline behind the box at every pause; it updates once when the box closes.
- **Lighter photos and recordings.** Photos kept as taken, extra photos picked with them and finished recordings are saved straight from the file instead of being loaded into memory twice.
- **Widgets in Vazirmatn.** On a Persian phone, the home-screen widgets now use the app's own Persian font. The widget picker shows real sample rows for the Timeline and Recap widgets instead of an empty card, the Cycle ring grows with the widget, and the capture buttons respond to touch.
- **A quieter grid.** Grid tiles carry only a hint of their kind's colour now, and a day folds away with motion as well as opening with it — by tap or by pinch.
- **A smoother timeline in a big library.** Picking a note, a reminder ringing or the daily summary arriving no longer makes Nex regroup every loaded note, and a sideways swipe along the tag row no longer folds the summary or loads older notes. The date under the filters also updates as soon as notes arrive or go.

## v2.6.28

- **A better grid view.** Card size now applies to the grid: compact fits three tiles to a row, standard and easier to read two. Tiles show more of each note — its words, a checklist's items with their ticks, the photo itself, a voice note's length — and a reminder with its time ("in 3 hours"). Urgent notes carry the same flame as in the list, the colours are calmer, and a day folds and opens smoothly, by tap or by pinch. Show in full no longer appears in a tile's menu, where it had nothing to do.
- **Clearer menu icons.** Urgent and Remind now look like Pin in a note's hold menu and its More actions: a filled icon while it is on, an outlined one while it is off.
- **Choose list or grid from the start.** The last welcome page asks how you want your notes laid out, as Settings → Appearance does.
- **Coming soon: Converter.** A new module on the way, shown under Modules: dates between the Persian, Gregorian and lunar calendars, and weights, lengths, temperatures and clothing, shoe and ring sizes between systems, offline.

## v2.6.27

- **Six new themes.** Bolder palettes that pair a deep colour with a bright one, each in light and dark: Lavender, Peach & charcoal, Bloom (maroon and mustard), Dusk (plum and peach), Coral and Sunflower (black and yellow). Find them in Settings → Appearance → Theme.
- **A grid view.** Settings → Appearance → View → Grid (or Home layout) shows your notes as tiles, two to a row, each in its kind's own soft colour, with the same days, pins and folds as the list. The list stays the default.
- **Pick a note from its icon.** Tap the round icon at the start of a card — the mark of its kind — to select it, the way a mail app selects from the avatar; tap it again to put it back. Holding and choosing Select still works.
- **Clearer colours in every theme.** A full contrast check of Light, Dark and Night across every palette: the Undo and Got it buttons on the message capsule were too faint to read in all of them and now stand out; filled boxes in the classic light theme, field edges in three palettes, and very bright accent colours you pick now all meet the readability standard.
- **A tidier daily nudge.** What is due now reads one item a line, the most pressing first: "Urgent: …", "Today at 10:00 · …", "Overdue: …". It used to be one run-on sentence behind a changing lead-in ("A quick reminder: Urgent: …"). A note written in the other language no longer jumbles its quotation marks, and the expanded notification no longer leaves empty lines under the text — the same goes for note reminders. The greeting above it is now in the app's language too, whatever script your name is written in.
- **Recent searches run again.** On the search screen, touching one of your recent or kept searches closed search instead of searching for it. It now runs that search.
- **Exported photos open as the right picture.** In a library export, two photos with the same file name were both saved, but the second note's Markdown pointed at the first one's file, so opened outside Nex it showed the wrong photo. Each note now links to its own.
- **Every search box works the same way.** The searches in Settings, Modules, What's new, the vault, Words, tags, languages and the rest now share one design: the same look, a clear button as soon as you type that resets the list at once, and Persian or English text running the right way as you type it.

## v2.6.26

- **Ready for Android 16.** Nex now targets the latest Android. On a tablet or an unfolded foldable it turns with the device instead of staying upright, with the notes kept to a comfortable reading width in landscape; photos taken there are saved the way you held the device. Phones stay in portrait as before.
- **Smoother opening and closing.** Opening a note, a page or a menu over the timeline used to rebuild every card on it, and closing it did the same again — the stutter as a note rose and fell. The timeline now stays as it is underneath. The wordmark in the corner now moves only when you touch it, instead of every few seconds on its own.
- **Liquid Glass is paused.** It was too heavy for some phones, so its switch has left Settings → Appearance until it is reworked, and the app uses its plain surfaces. A choice you made is kept for when it returns.
- **A pasted address becomes a link.** Paste a web address into an empty note with the paste button and the note turns into a link, saved with the page's title and summary instead of as a line of text. Tap Note to keep it as plain text.
- **One name for the daily nudge.** Settings, its sound and Android's notification settings now all call it the same thing, in both languages; Android's list no longer switches between two names.

## v2.6.25

- **Redesigned themes.** Choose from 14 palettes in Settings → Appearance, each with its own light and dark colours. Your saved theme returns automatically, custom accents keep their hue with readable text, and Liquid Glass follows the palette.

- **A scheduled note comes back whole.** Sending a note later used to return only its words: the title and the tags it was filed under were dropped while it waited. They come back with it now, and a note that carries files stays in the library instead of being scheduled away from them.
- **Backups survive a wrong clock.** If the phone's date moved backwards, automatic backups stopped for as long as it took the clock to catch up, and the copy just written could be treated as the oldest and pruned. Both now behave.
- **Backups without media are refused before restore.** Restoring one no longer closes the open library first, only to fail on a file that was never there. And a complete restore that fails no longer leaves a hidden undo step that would roll the library — and everything written after it — back on the next launch.

## v2.6.24

- **Liquid Glass now has depth.** With the material on, each pane is lit rather than merely tinted: the page's own colour comes through more vividly, a bevel catches the light along the top edge, a soft bounce lifts the bottom edge, and the top bar, dock, menus, dialogs and sheets throw a faint halo onto the page. Dark and Night have their own bounce and warmth, and high contrast still falls back to a solid surface.
- **A reminder marked Done stays answered.** If you press **Done** on a reminder before opening Nex, the daily nudge no longer brings that reminder back on the same day, even when the plan is built as the app starts. The note keeps its due date, so a repeating or future reminder still arrives on time.

## v2.6.23

- **Nex opens without the wait.** The opening animation used to hold every launch for two seconds, including a tap on the capture widget. It now plays in full only the first time a new version runs; every other launch goes straight from the icon to your notes the moment the library is ready.
- **On this day.** On a day with nothing due, the daily nudge can bring back a note you wrote on the same date in an earlier year — "A year ago today you wrote…" — instead of a general line. It follows your calendar (Persian or Gregorian), never uses deleted or set-aside notes, stays entirely on the phone, and has its own switch under Settings → Reminders and notifications.

## v2.6.22

- **Reminders from the modules respect the app lock too.** With the app lock on, a habit, medication, parking or appointment reminder still showed what it was about on the lock screen; only note reminders were hidden. Every reminder follows the lock now.
- **A habit reminder ticks the right day.** One that rang between midnight and your zone's offset from UTC logged its check against the previous day — and **Done** pressed from the notification could be thrown away as "not today". The day it registers against is now the day it actually rings on.
- **The daily nudge keeps saying something real.** A phone that delivers it late — an inexact alarm, a strict battery manager — no longer replaces the day's notes and reminders with a generic line, and a failed delivery no longer costs the day. The notification's channel name also follows the app's language instead of staying in the one it was created in.

## v2.6.21

- **Liquid Glass, rebuilt and switched back on.** The frosted material behind the top bar, menus, sheets, dialogs and the dock is new: noticeably more of the page's colour comes through, every pane catches a light along its top edge, and Dark and Night have their own tuning so a panel is finally visible against the page behind it. Off by default — turn it on in Settings → Appearance.
- **The glass top bar finally draws.** In the retired material the frosted strip behind the title silently rendered at zero height, so the title sat straight on the scrolling notes. It is a real band now, with the same hairline the panes carry.

## v2.6.20

- **Important notes reach Smart Summary.** Older urgent notes and reminders are considered even when they fall outside the timeline's newest 200 notes.
- **More reliable daily brief.** Pull-to-refresh is honoured during automatic updates, unnecessary refreshes are eliminated, and long notes no longer flood the greeting request.
- **Stop an on-device assistant answer.** The Stop button now works with the phone's own model too; late results are discarded and the question remains available to retry.
- **Clearer note names in assistant chat.** Captioned photos, recordings and files appear by their own captions in the conversation and source chips.
- **Useful error messages.** Follow-up searches distinguish timeouts, connection issues, rate limits and rejected keys instead of a generic failed reply.

## v2.6.19

- **A snappier library at every size.** Saving, editing and deleting a note no longer rereads the whole search index to find the one row it is changing, so every write — a capture, an edit, a tag, a reminder — costs the same on a large library as on a small one.
- **The home screen settles sooner after each change.** The tag filter row's live counts, and what is due back from Set aside, are answered from a narrow index built for exactly those questions, rather than by rereading every note in the library.
- **Opening a large library is faster.** The index check each open makes now asks its questions of the index's own keys instead of reading every indexed note, and the one-time reorganisation an upgrading library performs takes seconds where it took minutes.
- **Tag-filtered lists and reminders release on time.** Lists narrowed by a tag read the tag's own index, and Set-aside notes returning on schedule hand their list back sooner.

## v2.6.18

- **More readable surfaces.** Stronger contrast for vault bank cards, banners, module icons, tags, switches and urgent markers across Light, Dark and Night.
- **Better Persian typography.** More comfortable line height, legible counters and consistently sized attachment badges.
- **Quieter motion when requested.** Reduced-motion settings now apply to pages, sheets, camera, onboarding and loading indicators.
- **Clearer, gentler feedback.** Unified touch feedback for reminders, checklists and switches; faster banner exits, smoother filters and more efficient reminder-bell animation.

## v2.6.17

- **Larger files, clear refusals.** Ordinary attachments now allow 500 MB; oversized or unreadable selections explain why they were not imported.
- **Untagged appears only when useful.** The filter hides when every timeline note has tags and clears an empty active selection.
- **Undo keeps its promise.** Permanent trash deletion waits until its Undo actually closes, and AI edits keep an Undo button in compact editors.
- **Capture preserves unsaved work.** Failed writes stop media handoff; failed conversions keep the original reminder and retry without duplicating the converted note.
- **Reminder taps survive the lock.** Recurring reminders open their destination after unlocking.

- **Editing continues at the end.** Notes, captions and attachment captions open with the caret after the existing text.

- **Assistant answers use real library totals.** Counts come from the database; internal searches stay out of replies and interrupted cloud answers get one bounded retry.

- **Bottom navigation is easier to see.** A subtle outline and a distinct background separate the dock from content in Light, Dark and Night.
- **Navigation returns quietly after capture.** Closing capture restores the dock without the rotation and zoom animation.
- **Restore checks compatibility before changing your library.** Older supported libraries are upgraded on a temporary copy; incompatible or malformed backups leave the current library untouched.
- **Interrupted restores keep a recovery path.** Library, media and full-backup settings can return to the previous state; cleanup failures after a successful restore no longer report failure or stop the app opening.
- **A healthy backup can repair missing files.** Missing photos in the current library no longer prevent restoration, and the safety copy records which files were already missing.
- **Backup files keep their meaning when shared.** A library backup renamed to `.zip` is recognized, and shared rescue backups retain their missing-file report. Invalid appearance settings are rejected before installation.

## v2.6.16

- **An Undo can no longer be swallowed silently.** A plain banner arriving while an actionable one is still up waits its turn instead of eating it — and a banner replaced by a newer one leaves through the edge it came from, with its exit animation.
- **Banners keep their own time.** They arrive in half the time they used to, their words are readable from the first third of the entrance, the countdown starts once the entrance is over, scales with the message's length, and holding a banner pauses it.
- **Sending a note reads as success.** The capture sheet leaves as soon as the words are settled — the timeline reloads behind the closing animation — and the send button becomes a ✓ rather than greying the sheet out like a failure.
- **The first keystroke changes no sizes.** Paste keeps its column with only its icon fading, and the schedule hint waits for the words to be still, so nothing jumps around under the arriving keyboard.
- **Paste shows when there is something to paste.** The sheet asks — without reading the clipboard — on open and on return, so an empty clipboard no longer shows a button that visibly does nothing.
- **A link's Open sits on the toolbar.** Each note kind's primary action — Open for links and files, Edit for text — takes the first slot by rank, not by matching translated labels, which is why Open always used to hide behind More.
- **Long notes open the editor full screen.** Past about eight lines the editor owns the screen from the start instead of a 220px box, and ✕ and ✓ are its controls in either size.
- **Pickers arrive like the rest of the app.** The time and date pickers rise and settle on the app's own beat and scrim rather than Flutter's flat 150ms fade, and the assistant's settings sheet is the app's own sheet again.
- **The camera's wait is spoken.** While the sensor is being asked for, the panel shows a faint skeleton and says what it is doing — and six seconds in it offers the phone's camera app, before the timeout does.
- **Covered, not cleared.** Pulling the shade over the vault lays a blur across it and comes straight back with the form as it was — words, caret and place — instead of rebuilding it from a draft; being away past the grace period still locks.
- **The assistant hold hint gets a button.** "Got it" is a real button now rather than part of the sentence, and the hint keeps to the app's own label style — still shown only when the assistant can actually answer.
- **A toast leaves the way it arrived.** Its content's exit — a small settle and fade on the exit token — completes the entrance it always had.
- **A cut preview says so.** A multiline bilingual preview that runs out of rows ends in an ellipsis instead of reading as the note's ending, and blank lines are no longer spent from the budget.
- **A fast retreat is not a flick.** Pulling back through the middle to cancel a capture flick no longer fires the opposite side's shortcut; the opposite side still works by crossing its full arm.
- **The wide-window scale is said out loud.** Appearance now notes that a wide window draws everything at 90% of the chosen size — the factor was always there, silently, on the notes' own text too.
- **One clearance rule for the dock.** A single helper reserves the capture dock's room instead of the same sum written out screen by screen, and the dock itself gives way under an open keyboard.
- **Chosen Night hands over in black.** With Night chosen, the window between the system splash and the app's first frame is painted black instead of flashing Soft Dark's grey.

## v2.6.15

- **A tap in the search field is no longer a re-run.** Touching the field to move the caret or paste no longer restarts the whole search and re-fades the results; the keyboard's Search key now actually runs the query instead of just closing the keyboard.
- **Leaving search keeps your words.** With text typed, a touch outside the field now only lowers the keyboard — it never wipes the query. Clearing stays on the ✕ and Back.
- **One buzz per delete.** Deleting a note used to vibrate three times in a row (gesture, action, banner). Now the one confirming buzz is the whole receipt.
- **The assistant hold hint waits until it is true.** The "Hold + for the assistant" pill no longer appears for users whose assistant cannot answer yet.
- **A quick double-tap on Save no longer closes the page beneath.** The checklist editor's buttons are latched during the exit animation, like the capture sheet's.
- **Restored checklist drafts open with the caret at the end**, not in front of the first character — and swiping the editor down now asks before discarding, instead of silently keeping the text in drafts.
- **Checklist lines follow their own language.** In mixed Persian/English lists, each checkbox now sits beside the start of its own line on cards and in the detail sheet.
- **Enter in the assistant chat makes a new line.** The send button beside the field is the only thing that sends; on a physical keyboard Enter still sends and Shift+Enter breaks the line.
- **A note of nothing but spaces no longer leaves a card behind.** Saving a note of nothing but spaces now discards it, instead of leaving an empty card to delete by hand.
- **The chosen expense category stays in the row** even in a month that has none of it, so a stray filter can always be lifted.
- **Leaving the photo cropper asks only when something changed.** Waiting for the photo to load is not an edit.
- **Crop and annotation failures look and sound like failures** — a proper message in your language, not a success-styled banner with a raw exception in it.
- **PDF page arrows follow the reading direction** in Persian, agreeing with the swipe instead of arguing with it.
- **Smaller controls reach the 48dp touch floor.** The Undo banner's button and the voice speed chip now meet the app's own minimum touch size.

- **Passwords in the vault are masked.** The editor dots them while typing and the list dots them at rest; the eye beside either lends the real characters for a few seconds and covers them again by itself.
- **The editor's caret starts where the words start.** Opening a note no longer drops the caret after the last character; a recovered draft still opens with the caret at its end, where typing left off.
- **Merging tags says what it will do before it does it.** Both names and how many notes follow, with a receipt naming the tag that kept them — the same confirmation deleting a tag always had.
- **Back lifts the timeline's filter before it leaves the app.** A filtered list used to survive the Back key: now Back takes the filter off first, and only a second Back exits.
- **A pin says so, and shows the way.** Pinning from the menu or a swipe raises a short banner whose action scrolls to the pinned cards — and the five-pin limit now offers the same trip instead of a bare refusal. The button in the note sheet keeps its word, "Pin", and says the limit only when pressed there.
- **Capture keeps its buzzes to one per event.** The sheet's failure banners respect the haptics setting, a broken journal is announced once per sheet rather than per keystroke, and a capture that converts to a list or link no longer buzzes twice.
- **The day summary folds under a real scroll, not a tremble.** Four pixels used to close it — and save the closure for every launch after; now it takes a finger-dragged 56, lasts the session, and the preference belongs to its own chevron.
- **A typed complaint is guarded like typed words.** The feedback sheet asks before Back, a swipe or a tap outside closes over what was written.
- **Removing a tag from a note can be undone.** The ✕ now leaves a banner: the tag's name, and an Undo that puts it straight back.
- **Several tags in one visit.** The tag picker takes ticks in place and one Add commits them all — three tags on a note no longer cost three rounds of open, pick, wait for the close.
- **Technical tags read as themselves in Persian.** `C++`, `#work`, `v2.0!` keep their own order on the timeline's filter pills instead of coming out reversed.
- **One receipt for every copy.** The hold menu, the note sheet and the selection all use one voice; Android 13+ leaves the word to the system's own clipboard preview, and everywhere else the banner says it.
- **The hold menu answers the hold.** A tick when it opens, the card ducks a hair while it is up, and the menu hangs from the card's top edge rather than from under the finger.
- **Copied text is only the text.** Empty lines copy as lines, not as invisible zero-width spaces, and neighbouring lines whose boxes touch no longer glue together with spaces.
- **Home's tag filters take effect at once.** Tapping a tag, type or reminder filter now updates the notes on screen in the same breath; they used to keep showing the previous selection until something else rebuilt the screen.
- **Home's tag counts count Home.** The number beside a tag says how many notes on the timeline carry it — archived and set-aside notes no longer inflate it.
- **Code blocks read left-to-right inside Persian notes.** Fenced code in a Markdown note keeps its own direction, alignment and horizontal scrolling instead of being reordered by the note's Persian layout.

## v2.6.14

- **Working tag filters in search.** The Tags row finally appears in the search filter sheet, typing `tag:` finds your tags, and several chosen tags now mean "any of them" — the same as the timeline's filter chips.
- **An honest Undo in the trash.** Leaving the trash after deleting a note for good no longer leaves an Undo banner that cannot bring it back.
- **Reading an AI answer or a translation no longer closes the note.** Scrolling a long result inside its box stays inside the box, instead of taking the whole sheet with it.
- **Delete works from a recurring item's linked notes.** Deleting a linked note there now moves it to the trash with an Undo, instead of quietly doing nothing.
- **A friendlier link capture.** Pasting text that is not an address no longer dead-ends: Send keeps it as the note it already is and says so, a Clear button appears, and the "not a link" hint waits until you stop typing.
- **The back gesture keeps a recording in progress.** Leaving the recording sheet the way Android goes back now keeps the recording — the same as Stop — instead of throwing it away.

## v2.6.13

- **Faster opening of long notes and text files.** The first page appears with the detail sheet instead of waiting for it to finish opening.
- **Smoother reading and actions.** Long documents reveal progressively and keep menus and scrolling more responsive; Markdown blocks and whitespace stay intact.

## v2.6.12

- **Smoother returns from Settings and Recurring.** Unchanged recurring commitments no longer trigger a full Home screen redraw when closing these pages.
- **Reliable recurring updates.** Changes to schedules, completion history and attached details still appear, and today's completion counts refresh correctly after midnight.

- **Smoother navigation throughout Nex.** Unchanged screens in Threads, Library, Set Aside, note details, Home layout, and Intelligence no longer redraw unnecessarily after returning.
- **Real changes remain visible.** Notes, tags, attachments, and thread membership continue to update when edited.

## v2.6.11

- **Smoother return to Home.** Closing note details or returning from another page avoids unnecessary timeline rebuilding when nothing has changed.
- **Reliable note updates.** Actual changes to notes, reminders, tags and AI-enriched content continue to appear, even while filters are active.
- **Tidier circular note markers.** Reminder, urgent and attachment indicators now sit precisely on the main icon's rim rather than overlapping its centre.

## v2.6.10

- **Smoother scrolling with long notes.** Timeline previews now do far less work when a note contains lengthy text or Markdown, so the list responds more smoothly.
- **Lighter expand and collapse.** Opening or closing groups of long notes is faster, without changing the full contents of your notes or their appearance.

## v2.6.9

- **Precisely aligned note badges.** The centres of tag dots above and attachment, priority and reminder badges below now sit on the full-size note icon's actual circular rim. The main icon stays the same size even with multiple badges, and spacing adapts to the card density.
- **Three tags, without losing your data.** New notes cannot take a fourth tag. Older notes keep existing extra tags until you remove them in note details. Imports with more than three distinct tags on a note are rejected before saving any notes, with a clear warning rather than silently discarding tags.

## v2.6.8

- **A clearer capture button.** The + stays white on Nex blue while custom accent colours keep a legible icon.
- **Clearer timeline cards.** Circular note icons now show tag colours above and reminder, urgent and attachment marks below. Selection and ringing reminders use the same circle; selecting a ringing note acknowledges it without deleting its reminder.
- **More readable navigation and filters.** Tag filters show quiet note counts, while the floating navigation bar gets a fine outline and soft shadow.
- **Liquid Glass temporarily paused.** The option is disabled while its appearance is refined; the saved selection remains intact.

## v2.6.7

- **Night is now true OLED black.** A pure-black page, charcoal cards and softer text give Night its own quiet look.
- **Light feels calmer.** A white page and gentle grey cards make notes easier to scan, without decorative card borders or shadows.
- **Clearer fields and matching Android colours.** Text fields keep a slim visible outline; Android launch and home-widget colours follow the new look. Your accent, Liquid Glass and accessibility settings still work.

## v2.6.6

- **Soft Dark and a familiar Night.** Dark uses calm blue-grey surfaces and softer text, with fewer decorative borders and shadows. Night keeps the former dark look; System follows your device using the new Dark. Existing dark selections become Night. Custom accents and Liquid Glass remain available.
- **A steady Nex appearance.** Preset themes are temporarily unavailable while the main Nex look is refined; their saved choices are kept.
- **Correct note order in threads.** Notes stay in chronological order even when their saved timestamps have different precision.

## v2.6.5

- **Rescue library backups.** Keep recoverable notes and files even when some attachments are missing, with a clear missing-file list. Normal backups keep their complete-file checks.
- **More responsive libraries.** Capture stays available during sync network waits, and smart search does less repeated work in large libraries. Card status icons sit closer together with a consistent small bottom gap.

- **Complete private-vault backups.** Choosing Include private vault now carries its encrypted photos, recordings and files to the restored device. Large private lists and draft saving are lighter.
- **Safer sync and updates.** Unsent conflicting edits are kept as a separate note. Approved interrupted downloads can resume after restarting Nex; store copies continue to update only through their store. File saving and scheduled-note processing are more reliable.

## v2.6.4

- **Balanced timeline cards.** File names and one-line or multiline previews are vertically centred again. Reminder, attachment and urgent icons appear in that order with tiny separate halos that follow the card's press highlight. Reminder times and attachment counts are temporarily hidden on cards; their data and accessible descriptions remain available.

## v2.6.3

- **More room for your notes.** Timeline previews keep their full width in every card size, including three lines in Large. Reminder, urgent and attachment marks sit over the lower edge with a soft fade, while short notes stay fully visible and captions remain grey.

## v2.6.2

- **Uniform timeline cards.** Collapsed notes keep one height across text, photos, links, checklists and voice. Captions use a quieter preview line; reminder, urgent and attachment marks stay together in a separate area without empty slots.

## v2.6.1

- **A more useful smart summary.** Pending work, reminders and important notes take priority; routine completed habits no longer crowd them out.
- **Calmer capture and easier translation.** Paste fades smoothly as its space closes, and the whole translation language bar opens the picker.
- **Steadier timeline cards.** Reminder, attachment and urgent marks share the preview space on ordinary collapsed cards, while captions and expanded notes keep their room.
- **Optional assistant Memory.** Keep a short introduction behind a separate opt-in, with your existing text preserved. Assistant, smart-summary and Memory settings dim when AI is off.
- **One place for AI request history.** What left this device stays under Security and privacy.
- **More selective note summaries.** Long explanations are condensed instead of merely reformatted, while short or information-dense notes keep the room their facts need.
- **Reliable quick capture.** Notification shortcuts open the right capture tool even when the timeline widget is active.
- **Safer photo editing.** Clearing all drawings and text now asks for confirmation before removing your work.
- **Control over assistant reads.** Reading Recently Deleted or recurring items for an answer waits for your approval.
- **Clearer selected filters.** Selected tag labels remain readable in light, dark and Comfort themes, including custom accents.

## v2.6.0

- **Easier photo cropping.** Larger touch areas make all four crop handles easier to drag while keeping the visible crop controls in place.
- **A clearer assistant history.** Conversations are grouped by time with reply previews and a current-chat indicator. Individual deletion is in each conversation’s menu.
- **A steadier pull to refresh.** Reversing your drag closes the refresh strip before the notes scroll. A quiet Nex accent marks success, with separate handling for cancelled and failed refreshes.
- **Find notes without tags.** Untagged stays at the end of the tag row and works with note-type and reminder filters.
- **More room to write.** The capture clipboard fades away once you start writing and gives its space back to the editor; clearing the text brings it back.
- **Clearer recurring cards.** Countdown and exact time sit together, with balanced spacing and centred actions. The check button explicitly marks one occurrence done.
- **Captions for text notes.** Add a separate optional caption without replacing the note on its timeline card. Captions are included in search and AI context.
- **Mark what is urgent.** Use More Actions or the hold menu to add a small flame. Urgency is independent of Pin and keeps notes in their existing order.
- **Daily nudges without AI.** Get brief local reminders based on urgent notes, nearby or recently overdue reminders, unfinished checklists and recurring items. A fresh smart summary is optional; otherwise Nex uses local text, with varied prompts for quiet and empty libraries and at most one daily notification.

## v2.5.4

- **Clearer note summaries.** More compact summaries better preserve decisions, conditions and figures, with readable formatting and a full expanded view.
- **Safer backup restore.** Backups made with an unsupported database format are refused before replacing your library.
- **Markdown that comes back cleanly.** Re-imported Nex text and checklist exports keep their dates, tags and titles, without metadata or file IDs appearing as note text.
- **Assistant controls that apply throughout.** Image and voice settings also govern media sent from the assistant, including changes made while a chat is open.
- **Less work while you type.** Short searches stay local; meaning searches wait for a typing pause and cancel superseded requests. Unrelated settings changes no longer rebuild the app's themes.

## v2.5.3

- **A visible summary timestamp.** The home summary shows how long ago its last successful AI update was, with minutes and hours and an exact time in its tooltip.
- **Relevant habit settings.** The habit-sharing option appears only while Habits is active.
- **Portrait rewrites stay visible.** Keep reading the current portrait while its replacement is written; the new text and traits appear on the same page.
- **Useful pinned modules.** Compact home cards show local progress, review counts, upcoming occasions, the selected breathing session or cycle information in place of large module names.

- **Still, a quieter theme.** Warm neutral surfaces and a soft sage accent, in light and dark. Cards, panels and menus have no decorative borders or shadows; focus and error states remain clear.
- **Clearer Markdown conversion.** “Convert to Markdown” distinguishes converting a note inside Nex from saving a file to your device.
- **Open PDF and DOCX with Nex.** Choose Nex from Android’s Open with menu to keep and read these documents, just like Markdown files.
- **Know when the next turn is.** Recurring cards show a countdown and the exact due date and time alongside daily progress, amounts and snooze status when relevant.

## v2.5.2

- **Readable wide tables.** Markdown and DOCX tables scroll horizontally with readable column widths, while surrounding text stays within the page.
- **Consistent notifications.** Opening Nex keeps module notifications in the notification centre. In-app messages use the top capsule throughout Nex, including Undo and retry actions.
- **Notes stay at the heart of your brief.** Preset summaries keep useful note content alongside optional habit progress. Full has room for more topics, and Plain report also includes recent notes without reminders.

## v2.5.1

- **Habits in your brief, by choice.** Opt in to include relevant habit goals, progress and short statistics in the home summary and daily notification. Switching it off hides previous habit content while keeping the notes summary and independent reminders.
- **Useful habit reminders.** See which habit is due, mark a tick done, open an amount's progress form, or ask for a reminder later.
- **Notifications open the right place.** Module notifications lead to their item or relevant section, including when Nex was closed, while respecting the app lock.
- **Consistent home AI.** Greetings follow the app language even after a failed request. Changing the brief's length or style applies on return from settings, without waiting for the hourly refresh.
- **Better AI editing.** Auto style corrects and organises writing. All six tools better preserve meaning and key details; Undo and Save remain under your control.
- **Clearer What's New.** Release history focuses on useful features and important fixes, with concise titles and clearer Persian.
- **A matching filter button.** When search is hidden, the filter button shares the tag pills' height and style.

## v2.5.0

- **More useful summaries.** Keep key decisions, dates, figures and next steps in summaries suited to the content.
- **Translation in more languages.** Choose from 36 searchable languages. Long translations show progress and resume unfinished parts while Nex stays open.
- **Comfortable reading.** Expand long text-file previews and tap inline code in assistant replies to copy it. Text-selection highlights and Persian notifications are clearer.
- **A calmer smart summary.** Its border animates once per expansion and fades smoothly, without restarting when you return from a note.
- **Clearer AI failures.** Image and audio tools explain known file, connection and service failures. Calendar days work individually with TalkBack.

## v2.4.1

- **Habit tracking.** Plan flexible schedules, track progress and streaks, and set reminders that respect completed and resting days.

## v2.4.0

- **New personal tools.** Birthdays & occasions, Word by Word and breathing exercises join the module catalogue.

## v2.3.6

- **Close long notes easily.** The note handle stays within reach while reading long content.

## v2.3.4

- **Tidier note tools.** AI actions and bank-card menus are clearer; Scheduled has one home in the Library.

## v2.3.3

- **A clearer archive.** Archived notes open read-only, remember hidden AI results and offer easier actions.

## v2.3.2

- **Scheduled in the Library.** Find upcoming notes in their own section and navigate back from archive and trash more reliably.

## v2.3.1

- **Act from notifications.** Mark recurring items Done, undo archive and trash actions, and find What's New in About.

## v2.3.0

- **Reminders and archive.** Handle reminders from notifications and manage archived notes, tags, threads and trash more easily.

## v2.2.2

- **A livelier writing portrait.** The portrait appears smoothly as you scroll and offers more varied suggestions when generated again.

## v2.2.1

- **A faster large library.** Return to deeply scrolled timelines more smoothly; Nex no longer duplicates itself in recent apps after updating.

## v2.2.0

- **Set notes aside.** Hide notes from the home timeline without deleting them; reminder navigation and bank-card editing are more reliable.

## v2.1.15

- **Consistent menus.** Tags, threads and tools share one familiar menu appearance.

## v2.1.14

- **Shorter forms.** Module forms ask for essentials first, fit above the keyboard and follow your calendar.

## v2.1.13

- **Occasions and habit calendars.** Keep important dates and review or update habits on a monthly calendar.

## v2.1.12

- **More useful modules.** Track quitting progress, see loan totals by currency and understand price comparisons more clearly.

## v2.1.11

- **Habit and loan reminders.** Set daily habit reminders and due-date loan reminders, and copy price comparisons.

## v2.1.10

- **Visible video results.** Completed YouTube analysis results now appear correctly.

## v2.1.9

- **Persistent reminders.** Reminders stay visible until handled; video-analysis failures and limits are explained more clearly.

## v2.1.8

- **Know your AI provider.** Test its abilities, choose a listed model and see why a feature is unavailable.

## v2.1.7

- **Your writing portrait.** Get a personal reflection from your notes, analyse YouTube links and read compact cards more comfortably.

## v2.1.6

- **Better PDFs and playback.** Swipe PDF pages, tap videos to pause and restore desktop backups without losing phone preferences.

## v2.1.5

- **Smarter summary refresh.** Automatic summaries wait for relevant changes and at least an hour; PDF pages stay visible while the next loads.

## v2.1.4

- **PDFs and videos in notes.** Read PDFs, play videos with controls and add attachments to link notes.

## v2.1.3

- **Safer editing.** Incomplete AI replies keep the original text; large-text layouts and module drafts are more reliable.

## v2.1.2

- **Reliable AI retries.** Stop or retry assistant requests, keep complete original text and avoid stale translation-language results.

## v2.1.1

- **A steadier editor.** Changing editor size preserves text and Undo; restore backups without restarting and test providers before saving.

## v2.1.0

- **Better AI and backups.** Use separate supported AI models, restore complete backups and read more reminder text in notifications.

## v2.0.10

- **Voice through custom providers.** Transcribe voice using compatible custom AI gateways.

## v2.0.9

- **Smoother card changes.** Deleting, restoring, pinning and filtering notes have clearer, gentler feedback.

## v2.0.8

- **Clearer focus and waiting.** Search and assistant fields show focus smoothly, with clearer feedback while a reply loads.

## v2.0.7

- **Tidier AI results.** Compact tools and result tabs sit below notes; hide results without hiding the tools.

## v2.0.6

- **Choose caption changes.** Choose whether AI text replaces a caption or is added to it.

## v2.0.5

- **Lighter everyday use.** Scrolling and editing are lighter, with clearer labels for image and audio actions.

## v2.0.4

- **Useful image reading.** AI describes images and organises extracted text; add the result to a caption by choice.

## v2.0.3

- **Capture selected text.** Save text from other apps, edit attached images and search the compact module catalogue.

## v2.0.2

- **Better editing and glass.** Formatting preserves line breaks, editing scrolls faster and glass styling reaches more screens.

## v2.0.1

- **Modules to try.** Add optional personal tools and enjoy more consistent panels and menus.

## v2.0.0

- **Faster capture.** Paste without keyboard flicker, save photos directly and optionally enable Liquid Glass.

## v1.99.99

- **Capture and reminder polish.** Paste from the capture box, recognise repeat-reminder times and dismiss selection by tapping elsewhere.

## v1.99.98

- **A cleaner capture box.** Capture tools share one outline, and web addresses work as soon as you write them.

## v1.99.97

- **Capture in one place.** Switch between note, checklist, link and voice in one composer; flick + for shortcuts.

## v1.99.96

- **Ask about Nex.** The assistant explains Nex features; app locking and photo editing are more reliable.

## v1.99.95

- **A calmer timeline.** Collapsed summaries stay closed, reminder indicators fit better and unplayable audio explains the problem.

## v1.99.94

- **Audio opens again.** Opening voice notes and audio files works reliably again.

## v1.99.93

- **A shared audio player.** Recordings and attached audio share one player, and search is easier to dismiss.

## v1.99.92

- **Pin tools to home.** Pin favourite tools, reuse recent searches and see when a checklist is complete.

## v1.99.91

- **Reliable search and saving.** Meaning search works again; device exports and voice playback are more reliable.

## v1.99.90

- **Richer attachments.** Browse note photos together, attach voice clips and manage files with a hold.

## v1.99.82

- **Relevant meaning search.** Meaning search shows related notes instead of repeatedly returning unrelated results.

## v1.99.81

- **Better search order.** Exact word matches appear before meaning-based suggestions.

## v1.99.80

- **Share several files.** Import files together, reorder attachments and search text from attached photos.

## v1.99.70

- **More attachments.** Attach several files to one note and select multiple gallery photos together.

## v1.99.60

- **Only the tools you need.** Optional modules have their own catalogue, with Cycle as the first available module.

## v1.99.50

- **Notes open faster.** Details open with content ready, and folding days is smoother.

## v1.99.40

- **A clearer first run.** Preview your greeting and choose note types and appearance more easily.

## v1.99.30

- **Tidier personal tools.** Library, private tools and settings are easier to browse; sharing and receipts are more reliable.

## v1.99.20

- **Preview your appearance.** Choose themes visually, customise your profile and set gestures more easily.

## v1.99.10

- **Better personal tracking.** Voice input stays in the assistant composer; automatic backups and interactive Cycle controls improve.

## v1.99.9

- **Talk to the assistant.** Use voice with supported providers and attach media to private saved messages.

## v1.99.8

- **Faster, steadier use.** Search and long timelines are quicker, release notes support Persian and drafts recover more reliably.

## v1.99.7

- **More reliable private data.** Cycle stays hidden when locked, period dates cannot overlap and shared media keeps captions.

## v1.99.6

- **Cycle answers on your phone.** The local assistant answers period questions without sending that context to a cloud provider.

## v1.99.5

- **Better local conversations.** The on-device assistant handles more notes and longer conversations reliably.

## v1.99.4

- **A steadier local assistant.** Local startup is more reliable, and an unstable model is no longer offered.

## v1.99.3

- **Meaning search on your phone.** Find related notes using an on-device search model.

## v1.99.2

- **A more current summary.** The smart summary reads fresh notes and offers fuller results when requested.

## v1.99.1

- **Reliable model downloads.** Model downloads continue in the background and manual summary refresh works consistently.

## v1.99.0

- **Cycle widgets.** Add a Cycle widget or its discreet version; sheets close more easily with a downward swipe.

## v1.98.0

- **A more personal Cycle.** Track fertility signs, enable a gentle companion and receive guidance after your pregnancy due date.

## v1.97.0

- **Cycle for different stages.** Choose a Cycle mode suited to your circumstances or turn it off completely.

## v1.96.0

- **Cycle tracking.** Track your menstrual cycle on a dedicated profile page.

## v1.95.0

- **Schedule a note.** Choose when a note appears on the timeline; selecting several notes is smoother.

## v1.94.0

- **Save to your device.** Save notes and media where you choose, rename files and write in full screen.

## v1.93.5

- **Better problem reports.** Optionally attach diagnostics when sending feedback.

## v1.93.4

- **Better private tools.** Import passwords reliably, keep bank-card CVV2 and clear a private tool when needed.

## v1.93.3

- **Clearer calendar choices.** Language and calendar settings present their choices more clearly.

## v1.93.2

- **Clearer settings and copying.** Browse reorganised settings, copy line breaks and recognise tags by distinct colours.

## v1.93.1

- **Fewer permissions.** Nex no longer requests Android's media-location permission.

## v1.93.0

- **More useful reading.** Copy replies and text-file contents, read formatted captions and scroll the summary widget.

## v1.92.3

- **Smoother writing and photos.** Typing and photo capture are smoother on slower phones.

## v1.92.2

- **Better Persian search.** Search recognises Persian and Arabic letter variants; exports include reminders, recurring items and threads.

## v1.92.1

- **Visible theme details.** Theme backgrounds display correctly and the home announcement keeps its intended size.

## v1.92.0

- **A more capable assistant.** Work with more notes and settings; copying a photo prioritises your caption.

## v1.91.1

- **Smoother editing.** Opening and scrolling the editor is smooth again, preserving normal touch behaviour.

## v1.91.0

- **Comfortable bilingual writing.** Persian and English lines retain direction while editing; addresses and amounts remain left to right.

## v1.90.1

- **Reliable backups and downloads.** Phone backups work again, downloads continue outside Nex and recovery codes copy in one tap.

## v1.90.0

- **Select several notes.** Act on multiple notes, choose card sizes and explore a fuller Recurring page and new themes.

## v1.89.0

- **Measure Nex on your phone.** Optionally view speed measurements and include them with feedback.

## v1.87.0

- **Recover without a server.** Create encrypted recovery backups, with better screen-reader and large-text support.

## v1.86.0

- **Safer taps and translation.** A tap closes open card menus; bilingual translations retain line direction.

## v1.85.0

- **See what was sent.** Review AI activity to see what left your phone.

## v1.84.0

- **Nex's own camera.** Capture photos in a camera panel over the timeline without leaving Nex.

## v1.83.0

- **A new look.** New opening animation and selectable app icons refresh Nex's appearance.

## v1.82.0

- **Find the best match.** Search ranks stronger matches first and combines word and meaning results more usefully.

## v1.81.0

- **Know an answer's source.** Replies cite notes; threads, Quick Settings capture and a Recurring calendar improve organisation.

## v1.80.2

- **Reliable incoming shares.** Shared content survives busy saves; tapping an open note menu only closes it.

## v1.80.1

- **Customise the hold menu.** Choose long-press actions and close menus without triggering another action.

## v1.80.0

- **Faster private tools.** Unlock private tools together, convert documents into notes and swipe editors closed.

## v1.70.0

- **Flexible recurring plans.** Use calendar schedules, browse upcoming and overdue items and keep private saved messages.

## v1.60.0

- **A private local vault.** Protect passwords and bank details with device authentication and optional encrypted backup.

## v1.50.0

- **Keep unfinished work.** Resume more drafts, create complete backups and convert notes to Markdown and back.

## v1.40.0

- **Safer capture and restore.** Sharing and restoring are more reliable; editors warn before discarding unsaved work.

## v1.30.0

- **Edit saved photos.** Crop and edit library photos, with clearer note-detail actions.

## v1.22.2

- **Better photo viewing.** Previews retain proportions and full-screen photo gestures respond reliably.

## v1.22.1

- **More flexible search.** Find text inside words; photos and profile details are kept more reliably.

## v1.22.0

- **Lighter Liquid Glass.** Glass controls are clearer, with calmer bottom navigation.

## v1.21.1

- **Safer restoration.** Failed restores keep existing notes; text alignment and note order are more reliable.

## v1.21.0

- **Useful text selection.** Selection menus focus on Nex actions; links and code remain tappable.

## v1.20.1

- **Smoother Persian selection.** Selection handles and dragging work more naturally in Persian notes.

## v1.20.0

- **Select what you read.** Select and copy notes, captions and replies, with steadier editor selection.

## v1.19.0

- **Clearer brief settings.** Daily brief settings have a page of their own; dismissing the keyboard is easier.

## v1.18.0

- **Read Word with the assistant.** The assistant reads Word documents; photo zoom and brief-settings scrolling are more reliable.

## v1.17.0

- **Ask about photos and files.** The assistant reads a focused note's image or text file; photos support zoom.

## v1.16.0

- **Make the brief yours.** Choose content, tone and length, including a plain offline report.

## v1.15.0

- **Filter by several tags.** Combine tag filters, open Recurring on its own page and read welcome controls easily.

## v1.14.0

- **Navigation within reach.** Bottom navigation brings common destinations closer; summaries and replies feel more natural.

## v1.13.0

- **Clearer AI availability.** Turning AI off takes effect immediately; widgets open the timeline as expected.

## v1.12.0

- **Capture without waiting.** Saving no longer waits for AI; recurring reminders and bilingual editing are more reliable.

## v1.11.0

- **Recurring commitments.** Keep recurring tasks separately, choose schedules and manage them with the assistant.

## v1.10.0

- **A smart-summary widget.** Read your brief in its own widget; the assistant handles more actions and settings.

## v1.9.0

- **A fuller editor.** Write with more room and ask AI to correct, restyle, shorten or simplify text.

## v1.8.1

- **Better widgets and privacy.** Select several widget tags; locking and screenshots behave more predictably.

## v1.8.0

- **Edit checklists.** Update checklist contents and read two lines per note in the widget.

## v1.7.1

- **Control your widgets.** Choose content and size, with more reliable locking and notification-sound settings.

## v1.6.2

- **Simpler reminders.** Choose reminder times together and pick colours accurately.

## v1.6.1

- **A working timeline widget.** The home-screen timeline widget displays notes correctly.

## v1.6.0

- **Better recap and recovery.** The recap recognises notes; undoing deletion restores their original place.

## v1.5.5

- **Your timeline on home.** Use a timeline widget that respects app locking, with smoother shares and update downloads.

## v1.5.4

- **Private while locked.** Notes stay hidden during authentication and in recent apps when locking is enabled.

## v1.5.3

- **Safer large attachments.** Handle large files without freezing Nex, with a clear 100 MB attachment limit.

## v1.5.2

- **More reliable drafts.** Fast typing avoids extra drafts; large-file sharing is smoother and reminders respect lock-screen privacy.

## v1.5.1

- **Reliable reminder controls.** Cancelling the clock creates no reminder; video previews and scrolling are lighter.

## v1.5.0

- **Reminders while writing.** Set reminders during capture, filter upcoming reminders and recognise shared videos by their preview.

## v1.4.0

- **Read files in notes.** Preview text and Word, play audio, format text and resume interrupted update downloads.

## v1.3.2

- **Predictable gestures.** A tap closes swiped-open cards and swipe-back transitions are steadier.

## v1.3.1

- **Launch restored.** Fixes the issue that prevented the previous version from opening.

## v1.3.0

- **Reliable deletion and reminders.** Permanent deletion removes notes and their reminders; search filters and restore are more dependable.

## v1.2.7

- **Start writing immediately.** Fresh installs are ready for capture; the assistant no longer claims unfinished actions succeeded.

## v1.2.6

- **Clearer failures.** Microphone and search failures explain what happened and offer retry where available.

## v1.2.5

- **Steadier glass and writing.** Glass stays readable; mixed Persian-English text keeps its direction while typing.

## v1.2.2

- **Optional glass and app lock.** Choose Liquid Glass, complete your profile and protect Nex with device authentication.

## v1.2.1

- **Reminder settings restored.** Reminder and daily-nudge controls work correctly in installed release builds.

## v1.2.0

- **More reliable notifications.** Notification permission and reminder setup are more reliable.

## v1.1.0

- **Clearer assistant replies.** Internal commands stay out of replies; note details grow naturally with their content.

## v1.0.0

- **Repeat and organise.** Set repeating reminders, manage storage and jump from a reminder to its note.

## v0.9.9

- **Reliable reminders.** Reminder delivery and bilingual writing are more reliable.

## v0.9.8

- **More swipe actions.** Choose more card actions, preview Markdown and read formatted assistant replies.

## v0.9.7

- **Days and daily reminders.** Fold date groups, import Keep photos and choose a daily notification time.

## v0.9.6

- **An assistant on your phone.** Download a local model with pause and resume; copy assistant messages with a hold.

## v0.9.5

- **Import and translate.** Import Keep notes, translate text and ask the assistant by voice.

## v0.9.4

- **Reminders and chat history.** Set reminders, keep conversations and back up attached photos, audio and files.

## v0.9.3

- **A more natural assistant.** Hold capture to open the assistant and read better Persian replies and summaries.

## v0.9.2

- **Checklists and links.** Create lists and link notes, with an introduction and personalised greeting.

## v0.9.1

- **Personalise and capture.** Adjust size and colour, edit photos, search by meaning and send feedback.
