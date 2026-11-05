# reMarkable Paper Pro Templates: Interview Notes

Notes from interviewing the user about their workflow, to design productivity templates. Anonymized: this repo is public, so no names or identifying details.

## Device
- reMarkable Paper Pro (color E Ink, 11.8", 2160×1620 @ 229 ppi)

## Goal
- Custom templates that help with productivity

## Round 1: Context
- **Main uses:** daily planning; work tasks and projects
- **Biggest friction:** overwhelm (too much to do, so nothing feels doable); getting started; forgetting things
- **Current device use:** daily, so templates can plug into an existing habit
- **Planning horizon:** today plus this week (a daily page with a weekly view behind it)

## Round 2: Workflow
- **Task sources:** own head (random ideas and to-dos), a ticketing / project-management tool, meetings
- **System:** the Paper Pro is the hub, with everything living on the tablet
- **Planning time:** mornings
- **What helps when overwhelmed:** all four: brain dump first, pick just 1–3, time blocks, tiny first step

## Round 3: Look & format
- **Orientation:** planning happens in portrait, but the template should be as wide as the landscape view. In portrait the device scales it down (roughly 0.75–0.8×) to fit. When rotated to landscape, the page should fill the screen with no blank bars at the sides.
- **Scrolling:** the page should work in both orientations and scroll down without end. The structured part sits at the top, and everything below it is free space for notes.
- **Color:** color-coded, with different colors for different kinds of things (categories still to be defined)
- **Time blocks:** loose chunks (morning / midday / afternoon), no clock times
- **Format:** the user left it to me. Leaning toward native templates rather than a linked PDF, because only native templates can extend downward. Technical details to be checked before building.

## Round 4: Scope
- **Color code:** by section. Each part of the page gets its own color: brain dump, priorities, time chunks, notes.
- **First deliverable:** the daily page only. Weekly, meeting, and project pages come later.
- **Install:** comfortable with developer mode and SSH
- **Unfinished tasks:** carry over to tomorrow, so the daily page needs a "carried over" spot

## Draft daily page (top to bottom, landscape width)
1. **Carried over:** a few lines for tasks from yesterday
2. **Brain dump:** an open box to empty your head
3. **Today's 1–3:** three slots, each with a "first tiny step" line
4. **Morning / Midday / Afternoon:** loose time chunks
5. **Notes:** free space that extends downward with scrolling

## UX review (independent expert pass) and what changed
- **Adopted:**
  - Brain dump and priorities sit side by side at a fixed height, so the dump stays in view while choosing
  - #1 is visually dominant; #2 and #3 are a bonus
  - "First step" is an inline line under each priority
  - Time chunks are a short 4-line band for commitments and meetings
  - Added a "Tomorrow, start with:" line (sets up the next morning)
  - Color is thin accents only, no tinted fills (Gallery 3 dithers pastels), and no purple
  - Concrete sizes: 90 px line pitch, 60 px dot grid, 44 px checkboxes, 3 px rules at #B8B8B8
- **Not adopted (conflicted with user choices; raised with the user):**
  - Cutting "carried over": kept, but shrunk to one row
  - A single accent color instead of one per section: kept per-section colors

## Design implications so far
- **Page geometry:** canvas width = landscape width (2160 px on the Paper Pro). The fixed structure sits in the top section, with open note space below.
- **Morning flow on one page, top to bottom:** brain dump → pick 1–3 → tiny first step for each → put them in time blocks
- **Keep the daily page small:** 1–3 priorities, not a full list
- **Quick capture:** ideas from the user's own head need a fast place to land, on the daily page and in a persistent inbox
- **Meetings:** a light action-item area, since meetings produce tasks
- **Ticketing tool:** paper is the hub, but tickets live elsewhere. Leave room to jot ticket IDs rather than copying full tickets.
- **Weekly page:** holds everything else, so the daily page can stay small

## Round 5: Note-taking mods (custom XOVI extensions)
- **Brushes:** wants both quick pen presets (one-tap pen + color + size) and new stroke looks that don't exist on the device
- **Features wanted:** gestures, toolbar changes, template smarts (e.g. carry "Today's 1–3" forward)
- **Headline feature (user's words):** "I want to be able to tag a section of the screen I selected with the select tool, so I can circle something, tag as todo, and elsewhere on the tablet I can see everything I tagged as todo"
- **Approach:** build custom mods in this repo rather than only installing existing ones
- **Constraints learned:**
  - Stroke rendering and pen types are inside the closed-source notes app (xochitl). New brush looks inside regular notebooks would need native reverse engineering, and won't render in the desktop or mobile apps.
  - Pen presets, gestures, toolbar changes, and adding a menu item to the selection tool are all realistic as QMD (QML) patches.
  - The "everything tagged todo" view is realistic as an AppLoad app (its own window inside the notes app).

## Round 6: Todos screen feedback
- What matters is **spatial tagging**: circle writing, tag it, find it again later. A "done" state isn't needed and was removed.
- Expect many todos, so the list has to scale: paged list, per-notebook filter, safe file writes.
