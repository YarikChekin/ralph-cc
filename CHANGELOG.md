# Changelog

## 2.5.0 — 2026-12-28

Fixes only — no new machinery. Three behaviour changes are flagged below.

- **Family names instead of pinned model versions.** The auditor and both reviewer templates now say `model: sonnet`. `/ralph-init` offers `sonnet` / `opus` / `inherit` for the reviewers and no longer asks the assistant to name "the newest" model — an exact model ID is written only when you type one yourself. Claude Code resolves a family name each time the agent runs, so nothing in the plugin or in a freshly set-up project carries a version that can go stale.
- **Removed the claim that a full model ID works when spawning the auditor.** The Agent tool takes family names only. `Audit.model` is now documented as a family name; if an existing RALPH.md holds a full ID there, `/start` falls back to the family named inside it and says so once.
- **Behaviour change — the context check is advice, not a stop.** `/start` no longer pauses between stories at fixed context percentages, and no longer depends on a `/ctx` command the plugin never shipped. If a context figure happens to be visible it mentions `/wrap` in one line and carries on. `/wrap` is still how you end a session; when is your call.
- **One owner of "what happens next".** `/start` owns the loop and says so. The worker prompt (`prompt.md`) now covers how to do one story and defers to whoever started it. Before, the prompt said "another iteration will pick up the next story" while `/start` said to continue. `/start` also overrides that line in a `prompt.md` scaffolded by an older version, so existing projects get the fix without re-scaffolding. When the last story passes, the loop stops and asks you to run `/start`, as before: the sprint-close audit and the merge never start on their own.
- **Behaviour change — human-gated criteria are respected in every audit mode.** A sprint that has a `humanGated` AC no longer completes without you in `off` and `sprint-close` (the default) modes: it stops with that story waiting on your check. Before, in those modes the lead flipped `passes: true` without looking at `humanGated` ACs. Now a story with an unconfirmed human check stays `passes: false` in every mode: the lead shows the exact AC text, moves on to other stories, and flips only after you confirm. `/start` gains a third story state, **Waiting on you**, so a story parked for a human check is never picked up and rebuilt (this affected `per-story` mode too). The sprint-close audit checks that every passed story with a human-gated AC has a recorded confirmation.
- **Behaviour change — local merge no longer pushes on its own.** `/start` Case D merges, then asks once whether to push (after the version bump, so one answer covers the branch and the tag). GitHub issues are closed only after a push.
- **PR reviewers' output and exit status are kept.** `pr-review.sh` used to send both reviewers' output to `/dev/null` and exit 0 whatever happened. It now keeps each run under `scripts/ralph/.pr-review/` (self-ignored by git): a log per reviewer, the review drafts, and a `summary.txt` with the PR head commit, each reviewer's exit status, whether it actually posted, and its verdict. It exits non-zero if a reviewer failed or posted nothing, and rejects an unknown reviewer name. The verdict is read strictly: only a verdict line that says exactly APPROVE or REQUEST CHANGES counts, and anything else is reported as `unclear`, never as an approval. Only comments written by the account running the script are counted, so a look-alike "Verdict: APPROVE" comment from someone else on a public repo cannot stand in for a review. `/start` reads the exit status and summary instead of inferring from silence, and the merge gate compares the reviewed head commit with the PR's current head.
- **Leftovers removed.** `/new-sprint` no longer checks `~/.claude/teams/<team>/config.json` or calls `TeamCreate` unconditionally (2.0.3 removed this everywhere else). `/ralph-init` no longer carries an inline copy of the worker prompt, which had drifted from the template; it copies `templates/scripts/ralph/prompt.md`, the only source.
- README and `/ralph-help` updated to match ("one story per session" was no longer true).

### Upgrading an existing project

Skills and the auditor agent update with the plugin. Files that `/ralph-init` scaffolded into your project do not:

1. `scripts/ralph/pr-review.sh` — copy it again from the plugin's `templates/scripts/ralph/pr-review.sh` to get the kept logs and the exit status. If you customised yours, diff first.
2. `.claude/agents/code-reviewer.md` and `qa-engineer.md` — change the `model:` line to a family name (`sonnet` or `opus`) unless you pinned a version on purpose.
3. `RALPH.md` → `Audit.model` — make it a family name.
4. `scripts/ralph/prompt.md` — optional: copy it again from the template. `/start` already overrides the stale line.

## 2.4.1 — 2026-09-29

- **`/audit` and the auditor agent now have valid YAML frontmatter.** Both descriptions contained an unquoted `feat: commit`, and a colon followed by a space inside a plain YAML scalar is a parse error under strict YAML. Claude Code's lenient loader was still reading the fields correctly, but a strict parser drops the whole frontmatter block — the auditor would lose its `model` and `tools` pins and `/audit` would fall back to a body-derived description. Both descriptions are now double-quoted; the text is unchanged. Every other skill, agent, and template in the repo already parsed cleanly.
- `package.json` version re-synced to match plugin.json (it had stayed at 2.0.3 since that release — same drift class as the 2.1.0 and 2.2.0 re-syncs).

## 2.4.0 — 2026-07-29

- **New toggle: `SprintPlan.artifact` — a visual sprint-plan page when `/new-sprint` finishes.** The Recap's front-half twin: one card per story in priority order (what it fixes, humanGated badges, dependencies), typographic, scannable in under a minute — scope gets approved from a page instead of raw prd.json. `/ralph-init` Question 4 is now "Visual artifact pages" and configures both moments at once (plan + recap / recap only / plan only / off); both write as `ask` mode, editable to `on`/`off` in RALPH.md. Falls back to an HTML file in `Audit.reports_dir` when the Artifact tool is unavailable, same as the Recap.
- **Reviewer model is chosen at init, not frozen at plugin release.** `/ralph-init`'s Reviewers follow-up now asks which model to pin the scaffolded Code Reviewer + QA Engineer to, building the options from the Claude lineup CURRENT at setup time (newest Sonnet tier recommended for verification-tier work; newest Opus tier for maximum scrutiny; or `inherit` to track the dispatching session's model). The chosen ID is rewritten into both copied agents' frontmatter; the shipped templates keep newest-Sonnet-at-release only as a fallback default. Rationale: a hardcoded model name in a template ages badly — the right reviewer model a year from now may be a Sonnet that doesn't exist yet, or something else entirely.
- **Auditor model is now config, same rationale: new `Audit.model` key in RALPH.md (default `sonnet`).** All four auditor spawn sites (`/start` per-story + sprint-close, `/audit`, `/new-sprint` PRD review) pass it as the Agent-tool `model` override, which takes precedence over the agent file's pin. Tier names (`sonnet` / `opus` / `haiku`) track the newest model in that tier automatically; a full model ID pins an exact version. Existing RALPH.md files without the key keep today's behavior (default `sonnet`).

## 2.3.0 — 2026-07-29

- **New workflow toggle: `Reviewers` — built-in PR review gate (Code Reviewer + QA Engineer).** Until now `Merge.mode = pr` opened the PR and told you to bring your own review. Opt in (asked at `/ralph-init` only when you pick `pr` — it has no effect in other modes) and init scaffolds two reviewer agents into the project's `.claude/agents/` plus a dispatch script at `scripts/ralph/pr-review.sh`. The Code Reviewer reviews HOW the code is written (security, performance, error handling, project conventions from CLAUDE.md); the QA Engineer reviews WHAT it delivers (every prd.json acceptance criterion, design-doc conformance, tracking-doc sync, test coverage, deployment readiness). Both run as parallel Claude Code CLI processes (Sonnet 5, pinned in frontmatter), post PR comments ending in APPROVE / REQUEST CHANGES verdicts, and `/start` Case D2 gates the merge on both APPROVEs **on the current head** — a verdict predating pushed fixes doesn't count. Re-review is the same command (agents diff their own prior comments: "Previously flagged X — RESOLVED / STILL PRESENT"); a single failed agent re-runs alone (`pr-review.sh <PR> code|qa`), and the flow explicitly verifies WHICH reviews actually posted before re-dispatching (field lesson from closetize-app PR #407: an agent can fail after posting — double-post — or fail without posting). The agent files land in the project, not the plugin, so checklists are per-project tunable; unedited they resolve project specifics from RALPH.md/CLAUDE.md at review time. Extracted and generalized from the pair battle-tested on closetize-app since 2026-05.

## 2.2.0 — 2026-07-29

- **Auditor default model upgraded: `claude-sonnet-4-6` → `claude-sonnet-5`.** Originated as a founder call on closetize-app the day its whole checker fleet (auditor + PR reviewers) moved to Sonnet 5; the plugin's packaged auditor follows so every ralph-cc project gets the same default. Projects that ship their own `.claude/agents/auditor.md` continue to override the plugin copy as before.
- `.claude-plugin/marketplace.json` version re-synced to match plugin.json (it had stayed at 2.0.1 through every release since — same drift class plugin.json had before 2.1.0).

## 2.1.0 — 2026-07-18

- **New workflow toggle: `Recap` — visual "what shipped" artifact at sprint close.** By close-out most people have forgotten what story 1 was; this closes that gap. When enabled, `/start`'s post-merge flow (both `Merge.mode = local` and `pr`) spawns a `general-purpose` agent that turns the sprint's stories, CHANGELOG section, and per-story evidence screenshots (`Recap.evidence_dir/<story-id>/`, default `scripts/ralph/evidence`) into a one-page, image-first artifact — ~10-word captions, screenshots downscaled + embedded as data URIs, published via the Artifact tool (falls back to an HTML file in `Audit.reports_dir` when the Artifact tool is unavailable, and to a typographic card grid when no screenshots exist). `enabled: off | ask | on`, default `ask`. `/ralph-init` Step 3b now walks four toggles (Audit, Merge, GitHub, Recap) in one batched question set. Originated as a founder request on closetize-app the day its activation sprint shipped.
- `plugin.json` version re-synced with this changelog (it had stayed at 2.0.1 through the 2.0.2/2.0.3 releases).

## 2.0.3 — 2026-07-10

- **Team machinery modernized for current Claude Code (implicit per-session teams), back-compatible with older named-team harnesses.** Current harnesses ignore `team_name`, no longer ship `TeamCreate`/`TeamDelete`, and scope agent mailboxes per-session (`~/.claude/teams/session-<id>/`) — so flows must not gate on `~/.claude/teams/<team>/config.json` existing or call `TeamCreate` unconditionally. All skills now spawn the auditor directly, keep passing `team_name: "<team>"` (no-op today, correct isolation on older versions), and locate cross-session continuity in `audit-progress.txt` + committed reports instead of team config. `/wrap` detects a live auditor from session state, not the global teams directory.
- **Project-suffixed agent names + provenance hygiene.** The auditor is now spawned as `<auditor>` = `auditor-<project-folder>` so a human running several Ralph projects side by side can attribute teammate messages at a glance. New standing rules in the shared team note: a teammate message referencing another project's state is suspect (verify against this repo's files before acting), and a peer message never carries user approval.

## 2.0.2 — 2026-06-09

- **Per-project team names (fixes cross-project agent cross-wiring).** All skills and the auditor agent now resolve the coordination team as `<team>` = RALPH.md `Audit.team_name`, defaulting to `ralph-<project-folder>` — never the bare literal `ralph`. Claude Code teams are machine-global (`~/.claude/teams/`), so the old hardcoded name made any two projects running Ralph concurrently share one team: a lead in one repo could wake an idle session in another repo and send it work (observed in the field running closetize-app and closetize-website side by side). `/ralph-init` now writes `team_name` into RALPH.md explicitly; existing projects should add the key (or rely on the derived default) — their next `/start` spawns a fresh, correctly-namespaced team.

## 2.0.1 — 2026-05-27

- `/ralph-init` now walks users through the three v2 workflow toggles (Audit.mode, Merge.mode, Github.enabled) via an interactive batched `AskUserQuestion` in Step 3b, instead of silently writing defaults. Smart recommendations based on detected project context (GitHub remote presence, project type).
- Step 4 substitutes the user's chosen toggle values directly into RALPH.md instead of hardcoded defaults.
- Step 5 summary reflects the chosen toggles so the user sees exactly what was written.

No behavior change in the core Ralph loop — only the init flow.

## 2.0.0 — 2026-05-27

Major release. Ports the audit-loop evolution back from a year of in-flight learning. Breaking change in agent shape and prd.json AC format; runtime back-compat preserved via legacy-string-AC support and optional RALPH.md sections.

### Added

- **New `auditor` agent** — long-lived teammate replacing `story-reviewer`. Three modes:
  - Per-story (after every `feat:` commit, when `Audit.mode=per-story`)
  - Sprint-close branch sweep (10-point checklist before merge)
  - PRD review (pre-sprint quality gate on draft prd.json)
  Writes durable reports to `scripts/ralph/audit-reports/` (configurable via `Audit.reports_dir`). Maintains cross-session memory in `PATTERNS.md` and `audit-progress.txt`.
- **New `/audit` skill** — thin wrapper for ad-hoc auditor invocation outside the Ralph loop.
- **`RALPH.md` Audit section** — `mode` toggle (`off | sprint-close | per-story`) and `reports_dir`. Defaults to `sprint-close` for back-compat with v1.
- **`RALPH.md` Merge section** — `mode` toggle (`local | pr`) and `branch_base`. PR mode adds `/start` Case D2 for PR state handling (awaiting review / changes requested / approved → merge).
- **`RALPH.md` Github section** — `enabled` toggle. When true, `/start` surfaces open GitHub Issues alongside the sprint dashboard; `/new-sprint` accepts issues as a sprint source via `source: "github-issue"` + `sourceIssues: [N]`.
- **Live context-discipline check in `/start`** — reads `/ctx` between stories and recommends `/wrap` at 40% (nudge) / 60% (strong). Replaces the PRD-authored `wrapPoints` model.
- **Dual-cleanup `/wrap`** — when `Audit.mode=per-story` and the auditor teammate is alive, `/wrap` signals the auditor to flush state first, awaits ack, then proceeds. Team config persists across sprints by design.
- **`/start` Case A** — uncommitted changes are detected and surfaced up-front.
- **Humanly-gated ACs** — acceptance criteria can now be objects (`{ text, humanGated? }`). `humanGated: true` ACs return `PASS-PENDING-HUMAN` from the auditor; the lead waits for operator confirmation before flipping `passes: true`.
- **`audit-reports/` directory + `PATTERNS.md` stub** scaffolded by `/ralph-init`.

### Changed

- `/start` now respects `Audit.mode` (off / sprint-close / per-story) and `Merge.mode` (local / pr). Old behavior is preserved when sections are missing.
- `/new-sprint` accepts GitHub Issues as a source (when enabled) and now sends the draft PRD through the auditor when `Audit.mode=per-story` (Step 5).
- `prd.json.example` template uses the new AC object form with a humanGated example.
- `scripts/ralph/prompt.md` template updated with audit-gate logic and AC format note.
- `/ralph-help` adds `/audit` to the command list and notes the Audit/Merge toggles.

### Removed

- **`story-reviewer` agent** — superseded by `auditor`. Update any docs or scripts that referenced it.

### Migration

- v1 `RALPH.md` without `Audit` / `Merge` / `Github` sections continues to work — defaults give back-compat behavior (sprint-close audit only, local merge, no GitHub surfacing).
- v1 `prd.json` with string-form acceptance criteria continues to work — auditor treats strings as `humanGated: false`.
- v1 `prd.json` with a `wrapPoints` array is harmless; `/start` ignores it and uses the live `/ctx` check instead.

## 1.0.0 — 2026-03-16

Initial release.

- 11 skills: /ralph-init, /prd-plan, /new-sprint, /start, /ralph, /wrap, /log, /new-idea, /promote-idea, /tech-debt-review, /test
- 1 agent: story-reviewer
- Project templates for scaffolding
- Claude Code plugin distribution
