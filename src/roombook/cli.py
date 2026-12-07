"""Command line: roombook rooms | list | free | book | cancel."""

from __future__ import annotations

import argparse
import sys
from datetime import date, datetime

from .service import BookingError, BookingService, UnknownRoom
from .store import JsonStore

MESSAGES = {
    "OUTSIDE_HOURS": "outside the library opening hours",
    "BAD_LENGTH": "a booking must be between 30 minutes and 3 hours long",
    "NOT_ON_SLOT": "a booking starts and ends on the half hour (:00 / :30)",
    "OVERLAP": "the room is already booked at this time",
    "DAILY_LIMIT": "at most 2 active bookings per day",
    "OVER_CAPACITY": "the group is larger than the room capacity",
}


def build_parser() -> argparse.ArgumentParser:
    p = argparse.ArgumentParser(prog="roombook", description="Study-room booking at the Kinneret library")
    p.add_argument("--data", default="data", help="data folder (default: data)")
    sub = p.add_subparsers(dest="cmd", required=True)

    sub.add_parser("rooms", help="list the rooms")

    ls = sub.add_parser("list", help="bookings of a room on a day")
    ls.add_argument("--room", required=True)
    ls.add_argument("--day", required=True, help="YYYY-MM-DD")

    fr = sub.add_parser("free", help="free slots")
    fr.add_argument("--room", required=True)
    fr.add_argument("--day", required=True)
    fr.add_argument("--minutes", type=int, default=60)

    bk = sub.add_parser("book", help="new booking")
    bk.add_argument("--room", required=True)
    bk.add_argument("--student", required=True)
    bk.add_argument("--start", required=True, help="YYYY-MM-DDTHH:MM")
    bk.add_argument("--end", required=True, help="YYYY-MM-DDTHH:MM")
    bk.add_argument("--group", type=int, default=1)

    cn = sub.add_parser("cancel", help="cancel a booking")
    cn.add_argument("--id", required=True)
    return p


def main(argv: list[str] | None = None) -> int:
    args = build_parser().parse_args(argv)
    svc = BookingService(JsonStore(args.data))
    try:
        if args.cmd == "rooms":
            for r in svc.rooms():
                screen = "screen" if r.has_screen else "-"
                print(f"{r.id}\t{r.name}\tfloor {r.floor}\tup to {r.capacity}\t{screen}")
        elif args.cmd == "list":
            for b in svc.list_bookings(args.room, date.fromisoformat(args.day)):
                print(f"{b.id}\t{b.start:%H:%M}-{b.end:%H:%M}\t{b.student_id}\t{b.group_size}")
        elif args.cmd == "free":
            for s, e in svc.free_slots(args.room, date.fromisoformat(args.day), args.minutes):
                print(f"{s:%H:%M}-{e:%H:%M}")
        elif args.cmd == "book":
            b = svc.create_booking(
                args.room,
                args.student,
                datetime.fromisoformat(args.start),
                datetime.fromisoformat(args.end),
                args.group,
            )
            print(f"Booked: {b.id} | {b.room_id} | {b.start:%d/%m %H:%M}-{b.end:%H:%M}")
        elif args.cmd == "cancel":
            print("Cancelled" if svc.cancel_booking(args.id) else "no active booking with this id")
    except BookingError as err:
        for code in err.codes:
            print(f"Error {code}: {MESSAGES.get(code, code)}", file=sys.stderr)
        return 2
    except UnknownRoom as err:
        print(f"no such room: {err.args[0]}", file=sys.stderr)
        return 2
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
