#!/usr/bin/env python3
"""Report to an Uptime Kuma push monitor whether every Portainer stack that polls Git runs the
latest commit of its branch. Read-only: it only sends GET requests to Portainer.

Settings (environment):   PORTAINER_URL (…/api), REPO_URL, GRACE_MINUTES (default 20)
Credentials (systemd):    portainer-token, push-url
A new commit gets GRACE_MINUTES to roll out. If Portainer or GitHub can't be reached, nothing is
pushed and the monitor goes down by itself.
"""
import json, os, ssl, subprocess, time, urllib.parse, urllib.request
from pathlib import Path

cred = lambda name: (Path(os.environ["CREDENTIALS_DIRECTORY"]) / name).read_text().strip()
state = Path(os.environ.get("STATE_DIRECTORY", "/tmp")) / "main-seen.json"
tls = ssl.create_default_context()
tls.check_hostname, tls.verify_mode = False, ssl.CERT_NONE  # Portainer's own certificate

def portainer(path):
    request = urllib.request.Request(os.environ["PORTAINER_URL"] + path, headers={"X-API-Key": cred("portainer-token")})
    return json.load(urllib.request.urlopen(request, context=tls, timeout=20))

main = subprocess.run(["git", "ls-remote", os.environ["REPO_URL"], "refs/heads/main"],
                      capture_output=True, text=True, timeout=30, check=True).stdout.split()[0]
seen = json.loads(state.read_text()) if state.exists() else {}
if seen.get("commit") != main:
    seen = {"commit": main, "since": time.time()}
    state.write_text(json.dumps(seen))
rolling_out = time.time() - seen["since"] < 60 * int(os.environ.get("GRACE_MINUTES", 20))

live = {e["Id"]: e["Name"] for e in portainer("/endpoints")}
polled = [s for s in portainer("/stacks") if (s.get("AutoUpdate") or {}).get("Interval") and s["EndpointId"] in live]
behind = [f'{s["Name"]} ({live[s["EndpointId"]]})' for s in polled if s["GitConfig"]["ConfigHash"] != main]

if behind and rolling_out:
    status, message = "up", f"{len(behind)} of {len(polled)} stacks still updating"
elif behind or not polled:
    status, message = "down", "Not on the latest commit: " + ", ".join(behind or ["no polled stacks found"])
else:
    status, message = "up", f"{len(polled)} polled stacks on {main[:7]}"
print(status, message)
urllib.request.urlopen(cred("push-url") + "?" + urllib.parse.urlencode({"status": status, "msg": message[:200]}), timeout=20)
