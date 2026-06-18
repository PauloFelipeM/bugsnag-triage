---
name: bugsnag-triage
description: Use when the user wants to look at, fetch, triage, plan, or fix production errors from Bugsnag — e.g. "check bugsnag", "fetch the bugsnag errors", "what errors do we have", "fix the top errors", "any new exceptions". Works with any Bugsnag organization/project via the Data Access API.
---

# Bugsnag Triage

## Overview

Fetch open production errors from Bugsnag, rank them by impact, separate **real bugs from benign noise**, propose a plan, and fix the real ones with **behavior-preserving** changes. Default flow: **fetch → list → plan → execute**.

## Setup (one time)

1. In the skill folder, copy `.env.example` to `.env`.
2. Add your **Personal Auth Token** (Bugsnag → Settings → My account → Personal auth tokens; read access). Optionally set `BUGSNAG_ORG_ID` and `BUGSNAG_DEFAULT_PROJECT`.
3. `.env` is gitignored — **never echo the token or commit `.env`**. Access is read-only to `api.bugsnag.com`.

## Helper

`bugsnag.sh` (curl + python3) lives in this folder:

```bash
S="$(dirname "$0")/bugsnag.sh"   # or the path to this skill's bugsnag.sh
bash "$S" projects                       # list projects (id | name)
bash "$S" errors  [project_id] [class]   # open errors by event count; project_id
                                         #   defaults to BUGSNAG_DEFAULT_PROJECT
bash "$S" event   [project_id] <error_id> # latest event: message + app stack frames + metadata
```

Some orgs split one app across **multiple projects** (e.g. a server/backend project and a client/JS project). If the user's error class or route isn't in the default project, run `projects` and check the others.

## Workflow

1. **Fetch & list** — `errors` (add a class filter like `ErrorException` if the user named one). Present an impact-ranked table: events · users · class · message · route/context. State the total.
2. **Triage** — for each, decide **real bug vs. benign noise**. Real: SQL errors, type errors, wrong table/column, logic bugs, anything affecting users or money. Noise: uninitialized "undefined variable/index" in views that still render. Don't blanket-suppress noise; prefer fixing real bugs.
3. **Confirm root cause before fixing** — pull `event <error_id>` for the latest stack trace AND the **full** message, and read the `metaData` (request/session) — don't assume the cause from the grouped title. The exact error text (e.g. the SQL fragment a syntax error points "near") and the metadata usually name the bad input. The first app frame after the framework's error handler is the site; a `require`/`include` frame means the bug is in the included file.
4. **Plan** — list the intended fixes, grouped by root cause, each with a one-line behavior-preservation argument. Get a go-ahead for anything risky before editing.
5. **Execute** — apply the fixes, run the project's linter/tests, then commit following the project's conventions.

## Fix rules

- **Behavior-preserving by default.** Map the bad/missing input to the *same value the error path already produced* (usually `null`/`false`/`""`), minus the warning. Typical tools: null-coalescing, type/`isset`/`empty` guards, checking a value is an array/number before using it, initializing variables, quoting bareword keys.
- **Sensitive domains (pricing, billing, auth, permissions): never change a computed or semantic value just to silence an error.** Only suppress the noise, and confirm the intended behavior with the user first.
- **Don't access production datastores without authorization.** If you need to confirm schema or data, hand the query to a maintainer to run.
- **Verify before claiming success.** Lint/test with the project's own tooling; don't assert a fix works from reading code alone.
- **Commit** per the project's branch/commit conventions, one commit per logical batch. Never stage the skill's `.env`. Push only when asked.

## After deploy

Bugsnag event counts are the verification: once shipped, re-run `errors` and confirm the fixed ones stop recurring (reopen anything that doesn't). Say this rather than claiming success from the code change alone.

## Common mistakes

- Guessing the root cause from the grouped message instead of reading `event` (full message + metadata).
- Treating multiple projects of one app as a single project.
- Echoing the token, or committing `.env`.
- Blanket-suppressing noise instead of fixing the real bugs.