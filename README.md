# bugsnag-triage

A [Claude Code](https://claude.com/claude-code) **skill** for triaging production errors from [Bugsnag](https://www.bugsnag.com/): fetch open errors, rank them by impact, separate real bugs from benign noise, plan, and fix them with behavior-preserving changes.

Works with any Bugsnag organization/project via the read-only Data Access API. Nothing in this repo is tied to a specific app — you supply your own token and project ids locally.

## What it does

Default flow: **fetch → list → plan → execute**

- **Fetch & list** open errors, ranked by event count / affected users.
- **Triage** real bugs vs. benign "undefined variable/index" noise.
- **Confirm root cause** from the full message + event metadata before fixing (no guessing from the grouped title).
- **Plan**, then **execute** behavior-preserving fixes and verify via the project's own tooling.

## Requirements

- Claude Code (or another agent runtime that loads skills)
- `curl` and `python3` on PATH (used by the helper script)
- A Bugsnag **Personal Auth Token** with read access

## Install

Using the [skills CLI](https://github.com/vercel-labs/skills) (works with Claude Code, Cursor, OpenCode, and others):

```bash
npx skills add PauloFelipeM/bugsnag-triage                 # current project
npx skills add PauloFelipeM/bugsnag-triage --global        # all projects
npx skills add PauloFelipeM/bugsnag-triage -a claude-code  # target a specific agent
```

Or clone it straight into your skills directory:

```bash
git clone https://github.com/PauloFelipeM/bugsnag-triage ~/.claude/skills/bugsnag-triage
```

## Setup

In the installed skill folder:

```bash
cp .env.example .env
```

Edit `.env`:

- `BUGSNAG_AUTH_TOKEN` (required) — generate at **Bugsnag → Settings → My account → Personal auth tokens** (read access).
- `BUGSNAG_ORG_ID` (optional) — defaults to your first org if blank.
- `BUGSNAG_DEFAULT_PROJECT` (optional) — so commands can be run without a project id. Run `bugsnag.sh projects` to list ids.

`.env` is gitignored — your token is never committed.

## Usage

Ask your agent things like *"check bugsnag"*, *"fetch the bugsnag errors"*, or *"fix the top errors"*, and the skill drives the workflow.

The helper can also be run directly:

```bash
./bugsnag.sh projects                       # list projects (id | name)
./bugsnag.sh errors  [project_id] [class]   # open errors by event count (e.g. class=ErrorException)
./bugsnag.sh event   [project_id] <error_id> # latest event: message + app stack frames + metadata
```

## License

MIT — see [LICENSE](LICENSE).