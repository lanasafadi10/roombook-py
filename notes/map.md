# roombook-py: code map

Notes on how the repo is laid out and how a booking flows through the code.
Line numbers refer to commit `12adb2b` (main) and will drift as the code changes.

**roombook** is a Python command-line app for booking study rooms at the Kinneret library. It is the
practice repo for the "Software Development with Claude" workshop, so it contains deliberate bugs and exercises.
Python 3.11+, no runtime dependencies, bookings stored as JSON files.

## Folder tree

```
roombook-py/
├── src/roombook/        application code (see "Modules" below)
├── tests/               pytest: conftest.py (fixtures), test_rules.py, test_service.py
├── data/                rooms.json (8 rooms), bookings.json — the "database"; never edit by hand (ADR 0001)
├── docs/
│   ├── specs/0000-booking-rules.md   the official definition of rules R1–R5
│   ├── adr/0001-json-file-storage.md why storage is plain JSON files
│   ├── issues/001, 002              workshop tasks (two bugs)
│   ├── arena/                       core-rules.md / tunable-rules.md, used in a later session
│   └── architecture-*.png           layer diagram shown in the README
├── checkpoints/         patches + apply.sh to catch up to a session's finished state
├── .github/workflows/ci.yml  CI (tests + lint)
├── pyproject.toml       package setup, the `roombook` command, pytest/ruff config
└── setup-report.txt     output from the workshop setup step
```

## Modules (`src/roombook/`)

Layers: **CLI → BookingService → rules**, and **BookingService → store → JSON files**.

| File | Role |
|---|---|
| `__init__.py` | Marks the package; re-exports `Room`, `Booking`, `overlaps`, `validate_booking`, `BookingError`, `BookingService`. Version 0.1.0. |
| `models.py` | Data types. `Room` (id, name, capacity, floor, has_screen; frozen). `Booking` (id, room_id, student_id, start, end, group_size, cancelled) with `day` / `minutes` properties and `to_dict` / `from_dict` for JSON. |
| `rules.py` | Rules R1–R5 as pure functions (no I/O). `opening_hours`, `overlaps`, `_on_slot`, and `validate_booking`, which returns a list of error codes (empty = valid). |
| `service.py` | `BookingService`: room lookup, `create_booking`, `cancel_booking`, `list_bookings`, `free_slots` (tries every 30-minute start and keeps those without `OVERLAP`). Raises `BookingError(codes)` and `UnknownRoom`. |
| `store.py` | Storage, same three methods on both classes (`load_rooms`, `load_bookings`, `save_bookings`). `JsonStore` uses `data/*.json`; `MemoryStore` keeps everything in memory for tests. |
| `cli.py` | The `roombook` command: `rooms`, `list`, `free`, `book`, `cancel`. Only parses arguments, calls the service and prints. Maps error codes to messages (`MESSAGES`); errors exit with code 2. |

## End-to-end flow: `roombook book`

Example: `roombook book --room R101 --student 315000111 --start 2026-12-06T12:00 --end 2026-12-06T13:00 --group 3`

### 1. Entry point
| # | Where | What happens |
|---|---|---|
| 1 | `pyproject.toml:12` | `roombook = "roombook.cli:main"`, so the command runs `main()`. |
| 2 | `cli.py:50` `main(argv)` | Starts. |
| 3 | `cli.py:22` `build_parser()` | Defines the options (`book` at lines 37–42); `.parse_args()` reads them. Everything is a string except `--group` (`int`). |
| 4 | `cli.py:52` | `JsonStore(args.data)` (`store.py:27`) only computes the paths to `rooms.json` / `bookings.json`; nothing is read yet. Then `BookingService(store)` (`service.py:22`). |
| 5 | `cli.py:64–71` | The `book` branch converts `--start` / `--end` with `datetime.fromisoformat` and calls `svc.create_booking(...)`. |

### 2. `BookingService.create_booking` (`service.py:37–60`)
| # | Line | Call |
|---|---|---|
| 6 | `:45` | `self.room(room_id)` (`:30`) → `self.rooms()` (`:27`) → `JsonStore.load_rooms()` (`store.py:32`) reads `rooms.json`, builds `Room(**r)`. No match → `UnknownRoom` (`service.py:34`). |
| 7 | `:46` | `self.store.load_bookings()` (`store.py:36`) reads `bookings.json` (or `[]` if missing); each entry goes through `Booking.from_dict()` (`models.py:48`). |
| 8 | `:47–54` | Builds the new `Booking`; id = first 8 hex chars of `uuid4`. |
| 9 | `:55` | `validate_booking(booking, room, existing, group_size)` → `rules.py:41`. |

### 3. Validation (`rules.py:41–85`)
| Rule | Line | Check |
|---|---|---|
| R1 | `:52` | `opening_hours(date)` (`:25`): Saturday closed, otherwise 08:00–22:00; start and end on the same day. |
| R2 | `:62–64` | Length 30–180 min (`Booking.minutes`, `models.py:33`); `_on_slot()` (`:37`) requires :00 / :30. |
| — | `:67` | `active` = existing bookings, minus cancelled ones and the booking itself. |
| R3 | `:70–74` | `overlaps()` (`:32`) against every active booking in the same room. |
| R4 | `:76–79` | Student already has ≥ 2 active bookings that day, across all rooms (`Booking.day`, `models.py:29`). |
| R5 | `:81–83` | Group size > room capacity. |
| | `:85` | Returns all error codes; every rule runs, so one booking can get several codes. |

### 4. Saving (`service.py`)
| # | Line | What happens |
|---|---|---|
| 10 | `:56–57` | Any errors → `raise BookingError(errors)`; nothing is saved. |
| 11 | `:58` | Appends the new booking to the list loaded in step 7. |
| 12 | `:59` | `JsonStore.save_bookings(list)` (`store.py:42`): creates `data/` if missing, calls `Booking.to_dict()` (`models.py:36`) on each booking, and **rewrites the whole `bookings.json`** (UTF-8, `indent=2`). **The booking is now saved.** |
| 13 | `:60` | Returns the booking. |

### 5. Back in the CLI
- **Success:** `cli.py:72` prints `Booked: <id> | R101 | 06/12 12:00-13:00`; `main` returns 0 (`:82`).
- **`BookingError`:** `cli.py:75–78` prints `Error <CODE>: <message>` per code to stderr; returns 2.
- **`UnknownRoom`:** `cli.py:79–81` prints `no such room: …`; returns 2.

### Notes on the flow
- **Files are read several times per booking.** `rooms.json` is read in step 6; `bookings.json` is read in step 7 and rewritten in full in step 12.
- **No locking.** Two commands running at the same moment can overwrite each other's save. ADR 0001 accepts this for now.

## Mismatches between spec 0000 and the code

Checked by calling `validate_booking` and `BookingService.free_slots` with an in-memory store (no data files
touched) on 2026-12-07. The test suite passes (26 tests), so no current test catches either mismatch.

### 1. Back-to-back bookings are rejected (R3, issue 001)
- **Spec:** "Back-to-back bookings are allowed: 10:00–11:00 and 11:00–12:00 do not overlap."
- **Code:** `rules.py:34` is `return a_start <= b_end and b_start <= a_end`. With `<=`, ranges that only touch at
  11:00 count as overlapping. The fix is `<` on both comparisons.
- **Verified:** with R101 booked 10:00–11:00 on 2026-12-06, booking 11:00–12:00 returns `['OVERLAP']`.
  `free_slots` for that day doesn't offer 11:00 either, because it uses the same check (`service.py`, `free_slots`).

### 2. Friday is treated as a full day (R1, issue 002)
- **Spec:** "Sun–Thu 08:00–22:00, Fri 08:00–14:00, Saturday closed."
- **Code:** `opening_hours()` at `rules.py:25–29` handles only Saturday; every other day, Friday included, gets
  08:00–22:00.
- **Verified:** on Friday 2026-12-04, both 15:00–16:00 and the spec's own example 13:30–14:30 return `[]` (valid);
  the spec expects `OUTSIDE_HOURS`. `free_slots` on that Friday runs until 21:00–22:00. Saturday is rejected
  correctly.

### Checked and matching
- R2 (30–180 min, :00/:30 boundaries), R4 (≤ 2 per student per day, all rooms combined), R5 (capacity), and
  "cancelled bookings don't count" (`rules.py:67`) match the spec.
- The spec's 8 rooms match `data/rooms.json`.

## README vs. repo
The README's project map mentions files that don't exist yet: `docs/specs/TEMPLATE.md`, issues 003–004, and
`CLAUDE.md.example`. They are probably added in later workshop sessions.
