#!/usr/bin/env python3
"""
Bulk-create Uptime Kuma monitors from monitors.json (git-ignored; see
monitors.example.json).

Run this yourself, in your own terminal (not through an agent):

    python3 setup-uptime-kuma-monitors.py

It prompts for your Kuma admin username/password interactively (getpass,
never echoed, never written anywhere). Nothing is stored; the script logs
out at the end.

Idempotent: re-running skips any monitor whose exact name already exists.
"""
import getpass
import json
import sys
from pathlib import Path

from uptime_kuma_api import UptimeKumaApi, MonitorType, Event
from uptime_kuma_api.api import _convert_monitor_input, _check_arguments_monitor


def add_monitor(api, **kwargs):
    """
    uptime_kuma_api 1.2.1 predates Kuma's "conditions" column (added in a
    later Kuma migration as NOT NULL with no SQL-level default). The
    library never sets it, so the server-side JSON.stringify(undefined)
    trips the NOT NULL constraint on every add. Patch: build the payload
    the same way add_monitor() does internally, then inject the missing
    key with the same empty-list value Kuma's own frontend defaults to
    for a monitor with no conditions configured.
    """
    data = api._build_monitor_data(**kwargs)
    data["conditions"] = []
    _convert_monitor_input(data)
    _check_arguments_monitor(data)
    with api.wait_for_event(Event.MONITOR_LIST):
        return api._call("add", data)


def load_env():
    """Read scripts/.env (KEY=value lines). See example.env."""
    path = Path(__file__).resolve().parent.parent / ".env"
    if not path.is_file():
        sys.exit(f"Missing {path}; copy example.env to .env and fill it in.")
    pairs = (line.split("=", 1) for line in path.read_text().splitlines() if "=" in line and not line.startswith("#"))
    return {key.strip(): value.strip() for key, value in pairs}


KUMA_URL = load_env()["KUMA_URL"]
MONITORS_FILE = Path(__file__).resolve().parent / "monitors.json"
if not MONITORS_FILE.is_file():
    sys.exit(f"Missing {MONITORS_FILE}; copy monitors.example.json and fill it in.")
MONITORS = json.loads(MONITORS_FILE.read_text(encoding="utf-8"))

# Name of the Kuma notification to attach (must already exist in Kuma)
TELEGRAM_NOTIFICATION_NAME = MONITORS["notification"]
GROUP_DEFS = MONITORS["groups"]
HTTP_MONITORS = MONITORS["http"]  # group, name, url, accepted status codes
TCP_MONITORS = MONITORS["tcp"]  # group, name, host, port
PING_MONITORS = MONITORS["ping"]  # group, name, host


def existing_names(api):
    return {m["name"] for m in api.get_monitors()}


def main():
    username = input("Kuma admin username: ").strip()
    password = getpass.getpass("Kuma admin password (not echoed): ")

    api = UptimeKumaApi(KUMA_URL)
    try:
        api.login(username, password)
    except Exception as e:
        print(f"Login failed: {e}", file=sys.stderr)
        sys.exit(1)

    try:
        notifications = api.get_notifications()
        telegram = next((n for n in notifications if n["name"] == TELEGRAM_NOTIFICATION_NAME), None)
        if not telegram:
            print(f"WARNING: notification '{TELEGRAM_NOTIFICATION_NAME}' not found -- monitors created without alerting attached.")
        notif_ids = [telegram["id"]] if telegram else []

        have = existing_names(api)

        group_ids = {}
        for gname in GROUP_DEFS:
            if gname in have:
                g = next(m for m in api.get_monitors() if m["name"] == gname)
                group_ids[gname] = g["id"]
                print(f"SKIP group (exists): {gname}")
                continue
            r = add_monitor(api, type=MonitorType.GROUP, name=gname)
            group_ids[gname] = r["monitorID"]
            print(f"CREATED group: {gname}")

        created, skipped = 0, 0
        for group, name, url, codes in HTTP_MONITORS:
            if name in have:
                skipped += 1
                continue
            ignore_tls = "self-signed" in name
            add_monitor(api,
                type=MonitorType.HTTP,
                name=name,
                url=url,
                parent=group_ids[group],
                interval=60 if group != "04-public-services" else 300,
                maxretries=2,
                resendInterval=0,
                accepted_statuscodes=codes,
                ignoreTls=ignore_tls,
                expiryNotification=url.startswith("https://"),
                notificationIDList={str(i): True for i in notif_ids},
            )
            created += 1
            print(f"CREATED http monitor: {name}")

        for group, name, host, port in TCP_MONITORS:
            if name in have:
                skipped += 1
                continue
            add_monitor(api,
                type=MonitorType.PORT,
                name=name,
                hostname=host,
                port=port,
                parent=group_ids[group],
                interval=120,
                maxretries=2,
                notificationIDList={str(i): True for i in notif_ids},
            )
            created += 1
            print(f"CREATED tcp monitor: {name}")

        for group, name, host in PING_MONITORS:
            if name in have:
                skipped += 1
                continue
            add_monitor(api,
                type=MonitorType.PING,
                name=name,
                hostname=host,
                parent=group_ids[group],
                interval=120,
                maxretries=2,
                notificationIDList={str(i): True for i in notif_ids},
            )
            created += 1
            print(f"CREATED ping monitor: {name}")

        print(f"\nDone. Created {created}, skipped {skipped} (already existed).")
    finally:
        api.logout()
        api.disconnect()


if __name__ == "__main__":
    main()
