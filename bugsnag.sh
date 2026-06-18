#!/usr/bin/env bash
#
# Bugsnag Data Access API helper. Reads config from a ".env" file in this same
# folder (copy .env.example -> .env). Never prints the token. Needs curl + python3.
#
# Usage:
#   bugsnag.sh projects                          # list all projects (id | name)
#   bugsnag.sh errors  [project_id] [class]      # open errors, by event count
#                                                #   project_id defaults to BUGSNAG_DEFAULT_PROJECT;
#                                                #   optional class filter, e.g. ErrorException
#   bugsnag.sh event   [project_id] <error_id>   # latest event: message + app stack frames
#                                                #   (1 arg = error_id in the default project)
#   bugsnag.sh raw     <path>                    # raw GET against api.bugsnag.com (debug)
#
# Config (.env): BUGSNAG_AUTH_TOKEN (required), BUGSNAG_ORG_ID (optional),
# BUGSNAG_DEFAULT_PROJECT (optional). See .env.example.

set -euo pipefail

SKILL_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
API="https://api.bugsnag.com"

# Load .env from the skill folder (if present). Values already in the
# environment take precedence and are left untouched.
if [ -f "$SKILL_DIR/.env" ]; then
  set -a; . "$SKILL_DIR/.env"; set +a
fi

if [ -z "${BUGSNAG_AUTH_TOKEN:-}" ]; then
  echo "ERROR: BUGSNAG_AUTH_TOKEN not set. Copy .env.example to .env in $SKILL_DIR and add your token." >&2
  exit 1
fi

api() { # $1 = path (with leading /)
  curl -s -H "Authorization: token $BUGSNAG_AUTH_TOKEN" -H "X-Version: 2" "$API$1"
}

resolve_org() { # echoes an org id: configured one, else the first org on the account
  if [ -n "${BUGSNAG_ORG_ID:-}" ]; then echo "$BUGSNAG_ORG_ID"; return; fi
  api "/user/organizations" | python3 -c "$(cat <<'PY'
import sys, json
orgs = json.load(sys.stdin)
if not orgs:
    sys.exit("ERROR: no organizations visible to this token")
print(orgs[0]["id"])
PY
)"
}

default_project() { # $1 = passed project id (may be empty)
  if [ -n "$1" ]; then echo "$1"; return; fi
  if [ -n "${BUGSNAG_DEFAULT_PROJECT:-}" ]; then echo "$BUGSNAG_DEFAULT_PROJECT"; return; fi
  echo "ERROR: no project id given and BUGSNAG_DEFAULT_PROJECT is unset. Run 'bugsnag.sh projects' to list ids." >&2
  exit 1
}

cmd="${1:-}"; shift || true

case "$cmd" in
  projects)
    org="$(resolve_org)"
    api "/organizations/$org/projects?per_page=100" | python3 -c "$(cat <<'PY'
import sys, json
for p in json.load(sys.stdin):
    print(p["id"], "|", p["name"])
PY
)"
    ;;

  errors)
    pid="$(default_project "${1:-}")"; klass="${2:-}"
    q="/projects/$pid/errors?per_page=100&sort=events&direction=desc"
    q+="&filters%5Berror.status%5D%5B%5D%5Btype%5D=eq&filters%5Berror.status%5D%5B%5D%5Bvalue%5D=open"
    api "$q" | python3 -c "$(cat <<'PY'
import sys, json
klass = sys.argv[1] if len(sys.argv) > 1 else ""
d = json.load(sys.stdin)
if klass:
    d = [e for e in d if e.get("error_class") == klass]
d.sort(key=lambda e: -e.get("events", 0))
print(f'{len(d)} open errors' + (f' (class={klass})' if klass else ''))
print(f'{"EVENTS":>7} {"USERS":>5}  {"ID":24}  CLASS: MESSAGE  [context]')
for e in d:
    msg = (e.get("message") or "").replace("\n", " ")[:60]
    print(f'{e.get("events",0):>7} {e.get("users",0):>5}  {e["id"]:24}  {e.get("error_class","")}: {msg}  [{e.get("context","")}]')
PY
)" "$klass"
    ;;

  event)
    if [ $# -ge 2 ]; then pid="$1"; eid="$2"; else pid="$(default_project "")"; eid="${1:?error_id required}"; fi
    api "/projects/$pid/errors/$eid/latest_event" | python3 -c "$(cat <<'PY'
import sys, json
d = json.load(sys.stdin)
exc = (d.get("exceptions") or [{}])[0]
print("CLASS  :", exc.get("error_class"))
print("MESSAGE:", exc.get("message"))
print("CONTEXT:", d.get("context"), "| received", d.get("received_at"))
print("APP STACK FRAMES (vendor/closure filtered):")
n = 0
for fr in exc.get("stacktrace", []):
    fl = fr.get("file", "")
    if "/vendor/" in fl or fl.startswith("vendor/") or "serializable-closure" in fl:
        continue
    print(f'   {fl}:{fr.get("line_number")}  {fr.get("method","")}')
    n += 1
    if n >= 10:
        break
md = d.get("metaData", {})
if md:
    print("METADATA keys:", ", ".join(md.keys()))
PY
)"
    ;;

  raw)
    api "${1:?path required}"
    ;;

  *)
    sed -n '2,21p' "${BASH_SOURCE[0]}"; exit 1
    ;;
esac