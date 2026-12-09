<p align="center"><img src="icon.svg" width="96" height="96" alt="LifeLog icon"></p>

# LifeLog

A private journal, planner, task list and habit tracker in a single web page. Run the small local server and everything is saved to a SQLite database on your computer; or open the page on its own and it keeps everything in your browser. There is no account, and nothing leaves your computer unless you export a backup.

![LifeLog planner: a week of colour-coded events, all-day birthdays and anniversaries, and the day's tasks](docs/screenshots/planner.png)

## Features

- **Journal**: write entries with photos, videos and files placed inline in the text, and add a mood. A calendar sits on the left and a timeline (newest first) on the right, with a break between months.
- **Planner**: an Outlook-style day, work-week and week view.
  - Drag on the grid to create an event, drag an event to move it, and drag its bottom edge to resize it.
  - Drop tasks onto the grid to schedule them.
  - Repeating events (daily, weekly, monthly, yearly) and all-day events.
  - One-click 🎂 birthday and 💍 anniversary presets, which show the age or years.
- **Tasks**: a timeline of tasks on the calendar, with filters and overdue flags. Tasks can be done or cancelled, and a monthly chart shows how many were done, cancelled or left to do each day.
- **Habits**: a monthly habit tracker.
  - Daily check-ins with goals, progress bars and daily/weekly progress charts.
  - Weekly to-dos and monthly notes.
  - Favourites and drag-to-reorder.
  - A GitHub-style "year at a glance" heatmap per habit, with streaks.
- **Sleep**: log when you went to bed, when you woke up and how well you slept, from a quick "last night" form or any day on the calendar. Each month shows your typical (median) sleep, usual bedtime and wake-up, quality, nights that met your goal, and a chart of every night from bedtime to wake-up.
- **Tags**: tag journal entries, events and tasks, or type `#words` in an entry or a quick-add task. Search everything at once, and use `#tag` in the search box to filter by tag. A Tags card lists every tag; click one to see everything tagged with it, or rename or remove it everywhere.
- **Birthdays & anniversaries**: a left-panel card listing the next ones coming up.
- **Backup & restore**: export everything, including attachments, to a `.zip` and restore it on any device.
- Light and dark themes, keyboard shortcuts (`n` new item, `/` search everything), and installable as an app.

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

LifeLog is plain HTML, CSS and JavaScript with no build step. It can store your data in two ways.

### With the LifeLog server (recommended)

The server in [`server/`](server/app.py) saves everything to a SQLite database, and photos, videos and files to a folder, so your data no longer lives only in the browser. It needs [uv](https://docs.astral.sh/uv/), which installs Python and the dependencies the first time:

```bash
./startApp.sh
```

This starts the server and opens <http://localhost:8765> in your browser. On Windows, double-click `startApp.cmd` instead (install uv with `winget install astral-sh.uv`). Press Ctrl+C to stop it. If LifeLog is already running, the script just opens it. You can also start the server yourself with `cd server && uv run app.py`. Each change is saved to `data/lifelog.db`, and attachments go to `data/files/`. Set `LIFELOG_DATA` to keep them somewhere else, or `LIFELOG_PORT` to use another port. API docs are at <http://localhost:8765/api/docs>.

The first time the app talks to the server, it offers to copy anything already saved in that browser into the database. The server only listens on this computer and has no sign-in, so don't expose it to a network as it is.

### As a desktop app (macOS)

LifeLog can run like any other app, in its own window with its own icon:

1. Start the server automatically whenever you log in:

   ```bash
   ./autostart.sh install
   ```

   It runs quietly in the background and restarts if it ever stops unexpectedly. `./autostart.sh status` shows whether it's running, and `./autostart.sh uninstall` turns it off again. The server's log is in `~/Library/Logs/LifeLog.log`.
2. Open <http://localhost:8765> and install it:
   - **Safari**: File → Add to Dock…
   - **Chrome or Edge**: the install icon at the right of the address bar, or ⋮ → Cast, save and share → Install page as app…

LifeLog then opens from the Dock or Launchpad. Install it from `localhost`, not from GitHub Pages: the GitHub Pages copy keeps its own data in the browser and doesn't see your database.

### As a desktop app (Windows)

The same works on Windows 10 and 11, with [uv](https://docs.astral.sh/uv/) installed (`winget install astral-sh.uv`):

1. Start the server automatically whenever you sign in. In the LifeLog folder, run:

   ```bat
   autostart.cmd install
   ```

   This adds a "LifeLog server" shortcut to your Startup folder and starts the server now, hidden in the background. If it stops unexpectedly, it restarts. `autostart.cmd status` shows whether it's running, and `autostart.cmd uninstall` turns it off again. The server's log is in `%LOCALAPPDATA%\LifeLog\LifeLog.log`.
2. Open <http://localhost:8765> in Edge or Chrome and install it:
   - **Edge**: ⋯ → Apps → Install this site as an app
   - **Chrome**: the install icon at the right of the address bar, or ⋮ → Cast, save and share → Install page as app…

LifeLog then opens from the Start menu and can be pinned to the taskbar. As on macOS, install it from `localhost`, not from GitHub Pages.

### In the browser only

Without the server, for example on GitHub Pages, LifeLog keeps everything in the browser (IndexedDB). Serve the folder with any static web server:

```bash
python3 -m http.server 8000
```

Data stored this way is per browser and per address. Use **Backup** to move it between browsers or devices.

### Demo data

Add `?demo` to the address (for example <http://localhost:8765/?demo>) to add sample journal entries for September and November, and `?demo=clear` to remove them. Demo entries never touch your own entries.

## Files

| File | What it is |
| --- | --- |
| `index.html` | The whole app |
| `demo.js` | Sample-data generator, loaded only with `?demo` |
| `icon.svg`, `apple-touch-icon.png`, `icon-512.png` | App icons |
| `manifest.webmanifest` | Name and icons used when the app is installed |
| `startApp.sh` | Starts the server and opens the app |
| `autostart.sh` | Starts the server at login on macOS, so LifeLog works as a desktop app |
| `startApp.cmd`, `startApp.ps1` | The Windows version of `startApp.sh` |
| `autostart.cmd`, `autostart.ps1` | The Windows version of `autostart.sh`: starts the server when you sign in |
| `server/app.py` | The FastAPI server: SQLite storage, attachments and the API |
| `docs/screenshots/` | The images in this README |

Backups use [JSZip](https://stuk.github.io/jszip/), loaded from a CDN only when you back up or restore.
