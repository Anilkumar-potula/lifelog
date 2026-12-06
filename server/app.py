"""LifeLog backend: stores journal entries, planner items and habit months in SQLite,
and photos, videos and files in a folder next to it. It also serves the app itself.

Run it from this folder with:  uv run app.py   then open http://localhost:8765

Settings (environment variables):
  LIFELOG_DATA  folder for lifelog.db and files/ (default: ../data, next to index.html)
  LIFELOG_PORT  port to listen on (default: 8765)

It listens on 127.0.0.1 only and has no sign-in, so it is reachable from this computer only.
"""

import json
import os
import re
import sqlite3
import time
import uuid
from contextlib import asynccontextmanager, contextmanager
from pathlib import Path
from urllib.parse import quote, unquote

from fastapi import Body, FastAPI, HTTPException, Request
from fastapi.middleware.trustedhost import TrustedHostMiddleware
from fastapi.responses import FileResponse

APP_DIR = Path(__file__).resolve().parent.parent  # the folder with index.html
DATA_DIR = Path(os.environ.get("LIFELOG_DATA", APP_DIR / "data")).expanduser().resolve()
FILES_DIR = DATA_DIR / "files"
DB_PATH = DATA_DIR / "lifelog.db"
PORT = int(os.environ.get("LIFELOG_PORT", "8765"))

ID_RE = re.compile(r"^[A-Za-z0-9_-]{1,80}$")
DATE_RE = re.compile(r"^\d{4}-\d{2}-\d{2}$")
MONTH_RE = re.compile(r"^\d{4}-(0[1-9]|1[0-2])$")
# Only these app files are served; the data folder and this server's code never are.
STATIC = {
    "index.html": "text/html",
    "demo.js": "text/javascript",
    "icon.svg": "image/svg+xml",
    "apple-touch-icon.png": "image/png",
    "icon-512.png": "image/png",
    "manifest.webmanifest": "application/manifest+json",
}
INLINE_TYPES = ("image/", "video/", "audio/")

SCHEMA = """
CREATE TABLE IF NOT EXISTS entries (
  id      TEXT PRIMARY KEY,
  date    TEXT NOT NULL,          -- YYYY-MM-DD
  doc     TEXT NOT NULL,          -- the entry as JSON (attachments hold file metadata, not bytes)
  updated INTEGER NOT NULL
);
CREATE INDEX IF NOT EXISTS entries_date ON entries(date);
CREATE TABLE IF NOT EXISTS plans (
  id      TEXT PRIMARY KEY,
  date    TEXT NOT NULL,
  doc     TEXT NOT NULL,          -- event or task as JSON
  updated INTEGER NOT NULL
);
CREATE INDEX IF NOT EXISTS plans_date ON plans(date);
CREATE TABLE IF NOT EXISTS habits (
  id      TEXT PRIMARY KEY,       -- YYYY-MM, one document per month
  doc     TEXT NOT NULL,
  updated INTEGER NOT NULL
);
CREATE TABLE IF NOT EXISTS sleep (
  id      TEXT PRIMARY KEY,       -- YYYY-MM-DD, the morning you woke up; one night per date
  date    TEXT NOT NULL,
  doc     TEXT NOT NULL,          -- bedtime, wake time, quality, notes as JSON
  updated INTEGER NOT NULL
);
CREATE TABLE IF NOT EXISTS files (
  id       TEXT PRIMARY KEY,
  entry_id TEXT,                  -- NULL until an entry that uses it is saved
  name     TEXT NOT NULL,
  type     TEXT NOT NULL,
  size     INTEGER NOT NULL,
  created  INTEGER NOT NULL
);
CREATE INDEX IF NOT EXISTS files_entry ON files(entry_id);
"""


@contextmanager
def connect():
    con = sqlite3.connect(DB_PATH, timeout=10)
    con.row_factory = sqlite3.Row
    con.execute("PRAGMA foreign_keys = ON")
    try:
        with con:  # commits on success, rolls back on error
            yield con
    finally:
        con.close()


def init_db():
    FILES_DIR.mkdir(parents=True, exist_ok=True)
    with connect() as con:
        con.execute("PRAGMA journal_mode = WAL")
        con.executescript(SCHEMA)
        # uploads whose entry was never saved (e.g. the save failed) and are over a day old
        stale = con.execute(
            "SELECT id FROM files WHERE entry_id IS NULL AND created < ?", (now_ms() - 86_400_000,)
        ).fetchall()
        for row in stale:
            remove_file(con, row["id"])


def now_ms():
    return int(time.time() * 1000)


def check_id(value):
    if not isinstance(value, str) or not ID_RE.match(value):
        raise HTTPException(400, "Invalid id")
    return value


def file_path(file_id):
    return FILES_DIR / check_id(file_id)


def remove_file(con, file_id):
    con.execute("DELETE FROM files WHERE id = ?", (file_id,))
    try:
        file_path(file_id).unlink(missing_ok=True)
    except PermissionError:  # Windows: the file is being sent to the browser right now; leave it behind
        pass


def checked_doc(doc, doc_id):
    """An entry or plan: an object with the URL's id and a YYYY-MM-DD date."""
    if not isinstance(doc, dict) or doc.get("id") != doc_id:
        raise HTTPException(400, "The body must be an object whose id matches the URL")
    if not isinstance(doc.get("date"), str) or not DATE_RE.match(doc["date"]):
        raise HTTPException(400, "Invalid date")
    return doc


@asynccontextmanager
async def lifespan(_app):
    init_db()
    yield


app = FastAPI(title="LifeLog", lifespan=lifespan, docs_url="/api/docs", openapi_url="/api/openapi.json", redoc_url=None)
# Rejects requests whose Host isn't this computer, so other websites can't reach the API by DNS tricks.
app.add_middleware(TrustedHostMiddleware, allowed_hosts=["localhost", "127.0.0.1", "[::1]"])


@app.get("/api/health")
def health():
    return {"ok": True, "app": "lifelog", "version": 1}


@app.get("/api/stats")
def stats():
    with connect() as con:
        counts = {t: con.execute(f"SELECT COUNT(*) FROM {t}").fetchone()[0] for t in ("entries", "plans", "habits", "sleep", "files")}
        file_bytes = con.execute("SELECT COALESCE(SUM(size), 0) FROM files").fetchone()[0]
    db_bytes = sum(p.stat().st_size for p in DATA_DIR.glob("lifelog.db*"))
    return {**counts, "bytes": db_bytes + file_bytes, "data_dir": str(DATA_DIR)}


# ---------- Journal entries ----------

@app.get("/api/entries")
def list_entries():
    with connect() as con:
        return [json.loads(r["doc"]) for r in con.execute("SELECT doc FROM entries ORDER BY date, id")]


@app.put("/api/entries/{entry_id}", status_code=204)
def put_entry(entry_id: str, doc: dict = Body(...)):
    check_id(entry_id)
    checked_doc(doc, entry_id)
    atts = doc.get("attachments") or []
    if not isinstance(atts, list):
        raise HTTPException(400, "attachments must be a list")
    keep = set()
    for a in atts:
        if not isinstance(a, dict):
            raise HTTPException(400, "Invalid attachment")
        a.pop("blob", None)
        keep.add(check_id(a.get("id")))
    with connect() as con:
        missing = keep - {r["id"] for r in con.execute(
            f"SELECT id FROM files WHERE id IN ({','.join('?' * len(keep))})", tuple(keep))} if keep else set()
        if missing:
            raise HTTPException(409, f"Upload these files first: {', '.join(sorted(missing))}")
        con.execute(
            "INSERT INTO entries (id, date, doc, updated) VALUES (?, ?, ?, ?) "
            "ON CONFLICT(id) DO UPDATE SET date = excluded.date, doc = excluded.doc, updated = excluded.updated",
            (entry_id, doc["date"], json.dumps(doc), now_ms()),
        )
        if keep:
            con.execute(f"UPDATE files SET entry_id = ? WHERE id IN ({','.join('?' * len(keep))})", (entry_id, *keep))
        # files this entry no longer uses (removed while editing)
        for r in con.execute("SELECT id FROM files WHERE entry_id = ?", (entry_id,)).fetchall():
            if r["id"] not in keep:
                remove_file(con, r["id"])


@app.delete("/api/entries/{entry_id}", status_code=204)
def delete_entry(entry_id: str):
    check_id(entry_id)
    with connect() as con:
        for r in con.execute("SELECT id FROM files WHERE entry_id = ?", (entry_id,)).fetchall():
            remove_file(con, r["id"])
        con.execute("DELETE FROM entries WHERE id = ?", (entry_id,))


# ---------- Attachments ----------

@app.put("/api/files/{file_id}", status_code=201)
async def put_file(file_id: str, request: Request):
    path = file_path(file_id)
    name = unquote(request.headers.get("x-file-name", "file"))[:255] or "file"
    ftype = (request.headers.get("content-type") or "application/octet-stream")[:200]
    tmp = path.with_name(f".{file_id}.{uuid.uuid4().hex}.part")
    size = 0
    try:
        with open(tmp, "wb") as out:
            async for chunk in request.stream():  # streamed, so large videos don't fill memory
                size += len(chunk)
                out.write(chunk)
        tmp.replace(path)
    finally:
        tmp.unlink(missing_ok=True)
    with connect() as con:
        con.execute(
            "INSERT INTO files (id, name, type, size, created) VALUES (?, ?, ?, ?, ?) "
            "ON CONFLICT(id) DO UPDATE SET name = excluded.name, type = excluded.type, size = excluded.size",
            (file_id, name, ftype, size, now_ms()),
        )
    return {"id": file_id, "name": name, "type": ftype, "size": size}


@app.get("/api/files/{file_id}")
def get_file(file_id: str):
    path = file_path(file_id)
    with connect() as con:
        row = con.execute("SELECT name, type FROM files WHERE id = ?", (file_id,)).fetchone()
    if not row or not path.exists():
        raise HTTPException(404, "No such file")
    inline = row["type"].startswith(INLINE_TYPES) and row["type"] != "image/svg+xml"
    disposition = f"{'inline' if inline else 'attachment'}; filename*=UTF-8''{quote(row['name'])}"
    return FileResponse(path, media_type=row["type"], headers={
        "Content-Disposition": disposition,
        "Cache-Control": "private, max-age=31536000, immutable",  # a file id never changes content
        "X-Content-Type-Options": "nosniff",
        "Content-Security-Policy": "sandbox",  # an uploaded HTML/SVG file can't run script as the app
    })


# ---------- Planner ----------

@app.get("/api/plans")
def list_plans():
    with connect() as con:
        return [json.loads(r["doc"]) for r in con.execute("SELECT doc FROM plans ORDER BY date, id")]


@app.put("/api/plans/{plan_id}", status_code=204)
def put_plan(plan_id: str, doc: dict = Body(...)):
    check_id(plan_id)
    checked_doc(doc, plan_id)
    with connect() as con:
        con.execute(
            "INSERT INTO plans (id, date, doc, updated) VALUES (?, ?, ?, ?) "
            "ON CONFLICT(id) DO UPDATE SET date = excluded.date, doc = excluded.doc, updated = excluded.updated",
            (plan_id, doc["date"], json.dumps(doc), now_ms()),
        )


@app.delete("/api/plans/{plan_id}", status_code=204)
def delete_plan(plan_id: str):
    check_id(plan_id)
    with connect() as con:
        con.execute("DELETE FROM plans WHERE id = ?", (plan_id,))


# ---------- Sleep (one night per wake-up date) ----------

@app.get("/api/sleep")
def list_sleep():
    with connect() as con:
        return [json.loads(r["doc"]) for r in con.execute("SELECT doc FROM sleep ORDER BY date")]


@app.put("/api/sleep/{night}", status_code=204)
def put_sleep(night: str, doc: dict = Body(...)):
    checked_doc(doc, night)
    if doc["date"] != night:
        raise HTTPException(400, "A night's id is its date")
    with connect() as con:
        con.execute(
            "INSERT INTO sleep (id, date, doc, updated) VALUES (?, ?, ?, ?) "
            "ON CONFLICT(id) DO UPDATE SET doc = excluded.doc, updated = excluded.updated",
            (night, night, json.dumps(doc), now_ms()),
        )


@app.delete("/api/sleep/{night}", status_code=204)
def delete_sleep(night: str):
    if not DATE_RE.match(night):
        raise HTTPException(400, "Invalid date")
    with connect() as con:
        con.execute("DELETE FROM sleep WHERE id = ?", (night,))


# ---------- Habits (one document per month) ----------

@app.get("/api/habits")
def list_habits():
    with connect() as con:
        return [json.loads(r["doc"]) for r in con.execute("SELECT doc FROM habits ORDER BY id")]


@app.get("/api/habits/{month}")
def get_habits(month: str):
    if not MONTH_RE.match(month):
        raise HTTPException(400, "Use YYYY-MM")
    with connect() as con:
        row = con.execute("SELECT doc FROM habits WHERE id = ?", (month,)).fetchone()
    if not row:
        raise HTTPException(404, "No habits saved for that month")
    return json.loads(row["doc"])


@app.put("/api/habits/{month}", status_code=204)
def put_habits(month: str, doc: dict = Body(...)):
    if not MONTH_RE.match(month) or not isinstance(doc, dict) or doc.get("id") != month:
        raise HTTPException(400, "The body must be an object whose id is the YYYY-MM in the URL")
    with connect() as con:
        con.execute(
            "INSERT INTO habits (id, doc, updated) VALUES (?, ?, ?) "
            "ON CONFLICT(id) DO UPDATE SET doc = excluded.doc, updated = excluded.updated",
            (month, json.dumps(doc), now_ms()),
        )


# ---------- The app itself ----------

@app.get("/")
def index():
    return FileResponse(APP_DIR / "index.html", media_type="text/html", headers={"Cache-Control": "no-cache"})


@app.get("/{name}")
def static_file(name: str):
    if name not in STATIC:
        raise HTTPException(404)
    return FileResponse(APP_DIR / name, media_type=STATIC[name], headers={"Cache-Control": "no-cache"})


if __name__ == "__main__":
    import uvicorn

    print(f"LifeLog: http://localhost:{PORT}   data: {DATA_DIR}")
    uvicorn.run(app, host="127.0.0.1", port=PORT)
