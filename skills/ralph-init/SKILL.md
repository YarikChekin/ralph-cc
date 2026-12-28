---
name: ralph-init
description: Scaffold ralph-cc into a project — creates RALPH.md config, scripts/ralph/ directory, and doc templates. Run this once to set up ralph in any project.
---

# /init — Scaffold Ralph into a Project

You are the ralph-cc initialization skill. Your job is to scaffold the ralph workflow into the current project by creating template files and writing a RALPH.md configuration.

Follow these steps in order. Ask one question at a time. Do not skip steps.

---

## Step 1: Check for Existing Setup

Check if `RALPH.md` exists in the project root.

**If RALPH.md exists:**
- Read it and display the current configuration to the user in a readable format
- Ask: "Ralph is already initialized in this project. Would you like to **reconfigure** (re-run setup) or **abort**?"
- If abort: stop here, show the existing config, and suggest `/start` to begin working
- If reconfigure: proceed to Step 2 (existing files will be preserved, only RALPH.md will be rewritten)

**If RALPH.md does not exist:**
- Say: "No RALPH.md found — let's set up ralph in this project."
- Proceed to Step 2

---

## Step 2: Scaffold Directory Structure

Create the following files and directories. Use `mkdir -p` to create directories. For each file, only create it if it does NOT already exist — never overwrite existing project files (except RALPH.md during reconfigure).

### scripts/ralph/prompt.md

Copy the worker instructions from the plugin's template. The template file is the only source — this skill deliberately carries no copy of it.

1. Read `${CLAUDE_PLUGIN_ROOT}/templates/scripts/ralph/prompt.md`. (If that path does not resolve, the plugin root is the folder two levels above this skill's own folder.)
2. Write its content, unchanged, to `scripts/ralph/prompt.md`.

If the template cannot be read, stop and tell the user. Never write the prompt from memory.

### scripts/ralph/prd.json.example

Copy the example sprint format so users have a reference. Write the following content:

```json
{
  "project": "MyApp",
  "source": "prd",
  "sourceItem": "3.1",
  "branchName": "ralph/user-auth",
  "description": "User Authentication — signup, login, session management",
  "userStories": [
    {
      "id": "AUTH-001",
      "title": "Add users table and auth schema",
      "description": "Set up the database schema for user authentication.",
      "acceptanceCriteria": [
        { "text": "users table created with email, password_hash, created_at columns" },
        { "text": "Migration file added under the project's migrations directory" },
        { "text": "Typecheck passes" }
      ],
      "priority": 1,
      "passes": false,
      "testFlow": null,
      "notes": "Follow existing migration patterns in the project."
    },
    {
      "id": "AUTH-002",
      "title": "Create login screen with form validation",
      "description": "Build the login UI with email/password fields and client-side validation.",
      "acceptanceCriteria": [
        { "text": "Login form renders email and password fields" },
        { "text": "Client-side validation blocks invalid email format and short passwords" },
        { "text": "Inline error messages appear for invalid input" },
        { "text": "Typecheck passes" },
        { "text": "Operator confirms tab/enter focus behavior on a real keyboard", "humanGated": true }
      ],
      "priority": 2,
      "passes": false,
      "testFlow": null,
      "notes": "Follow existing form patterns in the codebase. Reuse the shared Input component if one exists."
    }
  ]
}
```

### scripts/ralph/progress.txt

Create with the initial structure. Use today's date:

```
# Ralph Progress Log
Started: [today's date]

## Codebase Patterns
(Discovered patterns are consolidated here — always read this section first)

---
```

Replace `[today's date]` with the actual current date.

### docs/tech-debt.md

Only create if it does NOT already exist. Write the following content:

```markdown
# Tech Debt

## Active Items

| ID | Origin | Severity | Effort | Description | Files |
|----|--------|----------|--------|-------------|-------|

## Resolved Items

| ID | Origin | Severity | Effort | Description | Resolution |
|----|--------|----------|--------|-------------|------------|
```

### docs/testing/issues.md

Only create if it does NOT already exist. Write the following content:

```markdown
# Testing Issues

| # | Severity | Feature | Description | Status |
|---|----------|---------|-------------|--------|

## Severity Levels
- **Blocker**: Can't continue testing or core feature broken
- **Major**: Feature broken, workaround exists. Fix before launch.
- **Minor**: Cosmetic or UX. Fix when convenient.
- **Polish**: Nice-to-have improvement. Backlog.

## Status Values
- **Logged**: Found, not yet addressed
- **Fixed**: Fixed and verified (include commit hash)
- **Deferred**: Intentionally postponed (include reason)
- **Won't Fix**: Decided not to fix (include reason)
```

### docs/ideas/_index.md

Only create if it does NOT already exist. Write the following content:

```markdown
# Ideas

Living index of product ideas. Use `/new-idea` to add new entries.

| Idea | Status | Effort | Value | File |
|------|--------|--------|-------|------|
```

### scripts/ralph/audit-reports/PATTERNS.md

Create if it does NOT already exist. Write a stub that the auditor will populate over time:

```markdown
# Auditor PATTERNS

This file is the auditor's distilled cross-session memory. The auditor reads it at the start of every session and curates it as it discovers new patterns.

**Curation rules:**
- Target ≤150 lines total. Quality over quantity.
- Replace stale entries (not just append). Merge duplicates.
- Group by category: schema gotchas, common miss patterns, project conventions, recurring spec errors.
- Each entry should be load-bearing — if removing it wouldn't hurt a future audit, drop it.

---

## Schema gotchas

(Populated as patterns are discovered.)

## Common miss patterns (project-specific)

(Populated as patterns are discovered.)

## Project conventions

(Populated as patterns are discovered.)

## Recurring spec errors in PRDs

(Populated as patterns are discovered.)
```

Also create an empty `.gitkeep` at `scripts/ralph/audit-reports/.gitkeep` so the directory persists even if PATTERNS.md is the only initial content.

**After scaffolding, tell the user what was created (list each file) and what was skipped (already existed).**

---

## Step 3: Auto-Detect Project Configuration

Silently scan the project to detect as much as possible. Do NOT ask the user anything yet — just gather data.

### What to scan

**Project identity:**
- `CLAUDE.md` → often contains project name, description, tech stack, and commands (check this FIRST — it's the richest source)
- `AGENTS.md` → may contain project context and conventions
- Directory name → project name (fallback)
- `package.json` → `name` and `description` fields
- `README.md` → first heading or description line
- `pyproject.toml` → `[project]` name and description
- `Cargo.toml` → `[package]` name and description
- `go.mod` → module name

**Project type (product vs feature):**
- Is the codebase empty or near-empty (just a README, no src/)? → likely `product` (new from scratch)
- Does substantial code already exist? → likely `feature`

**Quality commands:**
- `package.json` scripts → look for keys containing: `typecheck`, `tsc`, `type-check`, `lint`, `eslint`, `test`, `jest`, `vitest`, `e2e`, `playwright`, `cypress`, `maestro`
- `Makefile` → look for targets: `typecheck`, `lint`, `test`, `e2e`
- `pyproject.toml` → detect tools: `mypy` → `mypy .`, `ruff` → `ruff check .`, `pytest` → `pytest`, `playwright` → `playwright test`
- `Cargo.toml` → `cargo check`, `cargo clippy`, `cargo test`
- `go.mod` → `go vet ./...`, `golangci-lint run`, `go test ./...`
- `.github/workflows/*.yml` or `.gitlab-ci.yml` → grep for test/lint/typecheck commands

**E2E detection:**
- Look for `playwright`, `cypress`, `maestro`, `detox` in dependencies or config files
- If found, infer both the `e2e` command (run all) and `e2e_single` command (run one with `{flow}` placeholder)

### Present summary for confirmation

After scanning, show a single summary with everything you detected:

```
## Detected Project Configuration

| Setting | Value |
|---------|-------|
| **Name** | my-app |
| **Description** | A task management API |
| **Type** | feature (existing codebase detected) |
| **Typecheck** | `npm run typecheck` |
| **Lint** | `npm run lint` |
| **Test** | `npm test` |
| **E2E** | (none detected) |

Does this look right? Let me know what to change, or say **"looks good"** to continue.
```

**For any field that couldn't be detected**, show it as `(not detected — please provide)` and the user can fill it in.

**The user responds in one of three ways:**
1. **"looks good"** / **"yes"** / confirms → proceed to Step 3b with detected values
2. **Provides corrections** (e.g., "description should be X, and lint is `npm run lint:fix`") → update the values and proceed
3. **Asks to change specific fields** → update and show the summary again for confirmation

This should be **one interaction** for most projects. Only ask follow-up questions if critical fields couldn't be detected (name and description are the most likely to need user input for new/empty projects).

---

## Step 3b: Configure v2 Workflow Toggles

ralph-cc v2 introduces five workflow toggles in `RALPH.md` — Audit, Merge, GitHub, Recap, and (when merging via PR) Reviewers. Walk the user through them so they understand what they're opting into. Use `AskUserQuestion` with the four questions below in a single batched call (the tool caps at four questions per call); the fifth — Reviewers — is a conditional follow-up asked only when the user picks `Merge.mode = pr`, because it has no effect in any other mode.

**Auto-detection hints (use to set "Recommended" defaults):**
- If `.git/config` shows a GitHub remote → recommend `Merge.mode = pr` and `Github.enabled = true`
- If no `.git` directory or no GitHub remote → recommend `Merge.mode = local` and `Github.enabled = false`
- For solo / experimental projects (project type detected as `product` in Step 3a, very small codebase) → recommend `Audit.mode = sprint-close`
- For projects with existing test infrastructure or production-bound work → recommend `Audit.mode = per-story`
- Default the recommendation when truly ambiguous → all back-compat (`sprint-close` + `local` + `false`)

**Question 1 — Audit mode:**

> "How aggressively should the auditor verify work?"
>
> - **sprint-close** — auditor runs once before merge as a branch-level sweep. Lower friction. (Recommended for solo experimentation.)
> - **per-story** — auditor is spawned as a long-lived teammate; signs off after every `feat:` commit before the lead advances. Higher quality bar. (Recommended for production / research-grade work.)
> - **off** — no audit. Lead flips `passes: true` itself.

Mark whichever matches your project-context heuristic as "(Recommended)".

**Question 2 — Merge mode:**

> "How do you want to merge completed sprints?"
>
> - **local** — `/start` Case D merges directly to the base branch via `git merge`. No PR. It pushes only when you say yes. (Recommended when you don't use GitHub PRs.)
> - **pr** — `/start` Case D opens a PR via `gh pr create`; Case D2 handles approved/changes-requested states. Requires `gh` CLI installed and authenticated. (Recommended when you have a GitHub remote.)

**Question 3 — GitHub integration:**

> "Surface GitHub Issues in `/start` and let `/new-sprint` build sprints from issue numbers?"
>
> - **true** — `/start` shows open `gh issue list` results alongside the sprint dashboard; `/new-sprint` accepts issue numbers as a source (`source: "github-issue"`, `sourceIssues: [N]`); sprint-close auto-closes via `Fixes #N` keywords. Requires `gh` CLI installed and authenticated.
> - **false** — uses only local backlog/issues files (`docs/POST_MVP_IMPROVEMENTS.md`, `docs/testing/issues.md`).

**Question 4 — Visual artifact pages:**

> "Should ralph build founder-facing visual artifact pages at sprint milestones?"
>
> - **plan + recap** — a sprint-PLAN page when `/new-sprint` finishes (the sprint's scope at a glance — stories, priorities, what each fixes — before any work starts) AND the image-first "what shipped" RECAP after the sprint merges. (Recommended.)
> - **recap only** — only the sprint-close recap.
> - **plan only** — only the sprint-plan page.
> - **off** — neither.

Both artifacts are written to RALPH.md in `ask` mode (offered at the moment so the user decides each time); tell the user they can edit either to `on` (automatic) or `off` in RALPH.md. Maps to config as: `Recap.enabled` (ask/off) + `SprintPlan.artifact` (ask/off).

**Question 5 — PR Reviewers (conditional — ask ONLY if the user chose `Merge.mode = pr`, in a separate single-question `AskUserQuestion` call after the batch):**

> "Scaffold the PR reviewer pair (Code Reviewer + QA Engineer)?"
>
> - **true** — copies two reviewer agents into `.claude/agents/` and a dispatch script to `scripts/ralph/pr-review.sh`. At sprint close, `/start`'s PR flow runs both as parallel Claude Code CLI processes: the Code Reviewer checks HOW the code is written (security, performance, error handling, conventions), the QA Engineer checks WHAT it delivers (every acceptance criterion in prd.json). Each posts its review as a PR comment ending in an APPROVE / REQUEST CHANGES verdict, and the merge waits for both APPROVEs. (Recommended with `Merge.mode = pr`.)
> - **false** — bring your own review (manual, CI, or your own agents). `/start` opens the PR and stops until it's approved.

The reviewer files land in the PROJECT (not served from the plugin), so the user can tune the checklists per project — but the templates read `RALPH.md`/`CLAUDE.md` at review time for project specifics, so they also work unedited.

**Question 5b — Reviewer model (ask ONLY if Reviewers = true, in the same or a follow-up `AskUserQuestion` call):**

> "Which model family should the reviewer agents run on?"
>
> - **sonnet (Recommended)** — a family name. Claude Code resolves it to a concrete model each time the reviewers run, so nothing in the project goes stale.
> - **opus** — a family name, for maximum scrutiny on production-critical projects; slower and pricier.
> - **inherit** — no preference; the reviewers use the default of the Claude Code process that runs them.

Offer exactly these three. Do NOT name, suggest or look up a specific model version, in labels or descriptions. If the user wants an exact version they type the model ID themselves (the "Other" answer); write what they typed, unchanged. That is a deliberate pin and theirs to maintain.

The scaffold step below sets the `model:` frontmatter line in both copied agent files to the answer. The shipped templates already say `sonnet`.

After the user answers, briefly reflect back the chosen toggles:

```
Workflow toggles set:
  Audit.mode    = [choice]
  Merge.mode    = [choice]
  Github.enabled = [choice]
  Recap.enabled = [choice]
  SprintPlan.artifact = [choice]
  Reviewers.enabled = [choice — line present only if the question was asked]
  Reviewer model = [choice — only if Reviewers = true]

You can edit these in RALPH.md anytime, or re-run /ralph-init to reconfigure.
```

If the user picks `Merge.mode = pr` or `Github.enabled = true`, **silently verify** `gh` is installed (`gh --version`) and authenticated (`gh auth status`). If either check fails, warn the user once but proceed — the skill is configuration, not enforcement; the user can install/authenticate `gh` later.

**If Reviewers.enabled = true, scaffold the reviewer files now:**

1. Create `.claude/agents/` if it doesn't exist.
2. Copy from the plugin's templates (`${CLAUDE_PLUGIN_ROOT}/templates/…` — the same plugin root as the worker prompt in Step 2):
   - `templates/agents/code-reviewer.md` → `.claude/agents/code-reviewer.md`
   - `templates/agents/qa-engineer.md` → `.claude/agents/qa-engineer.md`
   - `templates/scripts/ralph/pr-review.sh` → `scripts/ralph/pr-review.sh`, then `chmod +x` it.
   Then set the `model:` frontmatter line in BOTH copied agent files to the user's Question 5b answer (a family name, `inherit`, or the exact ID they typed).
3. **Never overwrite an existing file silently.** If any target already exists (a project with its own reviewer definitions or dispatch script), show a short diff summary and ask before replacing — projects customize these on purpose.

---

## Step 4: Write RALPH.md

Write `RALPH.md` to the project root using the collected answers. Use this format exactly:

```markdown
# RALPH.md

## Project
Name: [project name]
Description: [description]
Type: [product | feature]

## Quality Commands
typecheck: [typecheck command or blank]
lint: [lint command or blank]
test: [test command or blank]
e2e: [e2e command or blank if not provided]
e2e_single: [e2e single command or blank if not provided]

## Documents
prd: docs/PRD.md
backlog: docs/POST_MVP_IMPROVEMENTS.md
design:
tech_debt: docs/tech-debt.md
issues: docs/testing/issues.md
ideas: docs/ideas/_index.md

## Testing (optional — only if using /test for manual testing)
test_plan: scripts/ralph/test-plan.json
test_progress: scripts/ralph/test-progress.txt

## Audit
mode: [from Step 3b — sprint-close | per-story | off]
reports_dir: scripts/ralph/audit-reports
team_name: ralph-[kebab-cased project folder name — MUST be unique per project; teams are machine-global]
model: sonnet

## Merge
mode: [from Step 3b — local | pr]
branch_base: main

## Reviewers
enabled: [from Step 3b — true | false; write false when the question wasn't asked (Merge.mode=local)]

## Recap
enabled: [from Step 3b Question 4 — ask if recap chosen, off otherwise]
evidence_dir: scripts/ralph/evidence

## SprintPlan
artifact: [from Step 3b Question 4 — ask if plan chosen, off otherwise]

## Github
enabled: [from Step 3b — true | false]

## Git
commit_format: feat: [{story_id}] - [{title}]
branch_prefix: ralph/
```

Leave optional fields blank (just the key with no value) if the user didn't provide them. Substitute the workflow-toggle values from Step 3b directly — do not hardcode defaults if the user picked something else.

---

## Step 5: Show Next Steps

After everything is written, display this summary:

```
Ralph initialized!

Created:
  RALPH.md                          — project configuration
  scripts/ralph/                    — agent instructions and sprint data
  scripts/ralph/audit-reports/      — durable audit memory (PATTERNS.md + per-story reports)
  docs/tech-debt.md                 — tech debt tracking
  docs/testing/issues.md            — bug tracking
  docs/ideas/_index.md              — idea capture

Workflow toggles in RALPH.md (from Step 3b — edit anytime to change):
  Audit.mode    = [user's choice]
  Merge.mode    = [user's choice]
  Github.enabled = [user's choice]
  Reviewers.enabled = [user's choice — include the .claude/agents/ + pr-review.sh lines in "Created" when true]

Next steps:
  1. Run /prd-plan to define your product requirements
  2. Run /new-sprint to create your first sprint
  3. Run /start to begin working
```

Adjust the "Created" list to reflect what was actually created vs skipped. If a file already existed and was not overwritten, note it as "already exists — skipped".

---

## Important Notes

- **E2E testing is always optional.** It only applies if configured in RALPH.md (the `e2e` and `e2e_single` fields). If not configured, all skills skip E2E references entirely — no `testFlow` field in stories, no E2E step in quality checks.
- **Never overwrite existing project files** (docs/tech-debt.md, docs/testing/issues.md, docs/ideas/_index.md) — only create them if they don't exist. RALPH.md is the exception during reconfigure.
- **This skill does NOT create a PRD.** That is `/prd-plan`'s job. `/ralph-init` saves the project name and type to RALPH.md, which `/prd-plan` reads to avoid re-asking.
- **Do NOT add AI co-author attribution to any commits.**
