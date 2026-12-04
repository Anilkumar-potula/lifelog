<p align="center"><img src="icon.svg" width="96" height="96" alt="LifeLog icon"></p>

# LifeLog

A private, offline-first journal, planner, task list and habit tracker in a single web page. Everything is stored in your own browser. There is no server and no account, and nothing leaves your device unless you export a backup.

![LifeLog planner: a week of colour-coded events, all-day birthdays and anniversaries, and the day's tasks](docs/screenshots/planner.png)

## Features

- **Journal**: write entries with photos, videos and files placed inline in the text, and add a mood. A calendar sits on the left and a timeline (newest first) on the right, with a break between months.
- **Planner**: an Outlook-style day, work-week and week view.
  - Drag on the grid to create an event, drag an event to move it, and drag its bottom edge to resize it.
  - Drop tasks onto the grid to schedule them.
  - Repeating events (daily, weekly, monthly, yearly) and all-day events.
  - One-click 🎂 birthday and 💍 anniversary presets, which show the age or years.
- **Tasks**: a timeline of tasks on the calendar, with filters and overdue flags.
- **Habits**: a monthly habit tracker.
  - Daily check-ins with goals, progress bars and daily/weekly progress charts.
  - Weekly to-dos and monthly notes.
  - Favourites and drag-to-reorder.
  - A GitHub-style "year at a glance" heatmap per habit, with streaks.
- **Birthdays & anniversaries**: a left-panel card listing the next ones coming up.
- **Backup & restore**: export everything, including attachments, to a `.zip` and restore it on any device.
- Light and dark themes, keyboard shortcuts (`n` new item, `/` search), and installable as an app.

## Screenshots

<table>
  <tr>
    <td width="50%"><img src="docs/screenshots/journal.png" alt="Journal timeline with photo entries and a calendar"><br><b>Journal</b>: a timeline of entries with inline photos and moods, newest first</td>
    <td width="50%"><img src="docs/screenshots/tasks.png" alt="Tasks timeline with to-do and completed tasks"><br><b>Tasks</b>: every task on a timeline, with filters and overdue flags</td>
  </tr>
  <tr>
    <td><img src="docs/screenshots/habits.png" alt="Monthly habit tracker grid with weekly progress rings"><br><b>Habits</b>: daily check-ins, goals, progress and weekly rings</td>
    <td><img src="docs/screenshots/habits-year.png" alt="Year-at-a-glance heatmaps for each habit"><br><b>Year at a glance</b>: a heatmap and streaks for every habit</td>
  </tr>
  <tr>
    <td><img src="docs/screenshots/birthday.png" alt="New event dialog with the birthday preset applied"><br><b>Birthdays & anniversaries</b>: one click makes a yearly, all-day event</td>
    <td><img src="docs/screenshots/dark.png" alt="LifeLog journal in the dark theme"><br><b>Dark theme</b>: follows your system, or switch it in the top right</td>
  </tr>
</table>

The screenshots use sample data.

## Run it

LifeLog is plain HTML, CSS and JavaScript with no build step. Serve the folder with any static web server, for example:

```bash
python3 -m http.server 8765
```

Then open <http://localhost:8765>.

Data is stored per browser and per address (IndexedDB). Use **Backup** to move it between browsers or devices.

### Demo data

Open <http://localhost:8765/?demo> to add sample journal entries for September and November, and <http://localhost:8765/?demo=clear> to remove them. Demo entries never touch your own entries.

## Files

| File | What it is |
| --- | --- |
| `index.html` | The whole app |
| `demo.js` | Sample-data generator, loaded only with `?demo` |
| `icon.svg`, `apple-touch-icon.png`, `icon-512.png` | App icons |
| `manifest.webmanifest` | Name and icons used when the app is installed |
| `docs/screenshots/` | The images in this README |

Backups use [JSZip](https://stuk.github.io/jszip/), loaded from a CDN only when you back up or restore.
