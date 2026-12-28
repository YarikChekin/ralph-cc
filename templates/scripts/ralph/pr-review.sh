#!/bin/bash
# pr-review — Run Code Reviewer + QA Engineer on a PR in parallel
#
# Usage:
#   bash scripts/ralph/pr-review.sh          # auto-detects PR from current branch
#   bash scripts/ralph/pr-review.sh 55       # review PR #55
#   bash scripts/ralph/pr-review.sh 55 code  # run only Code Reviewer
#   bash scripts/ralph/pr-review.sh 55 qa    # run only QA Engineer
#
# Both agents run as separate Claude Code CLI processes (parallel, independent
# context windows), resolved from this project's .claude/agents/ definitions
# (code-reviewer.md + qa-engineer.md, scaffolded by /ralph-init). Each posts
# its findings as a GitHub PR comment ending in an APPROVE / REQUEST CHANGES
# verdict.
#
# Output is kept. Every run gets its own folder:
#   scripts/ralph/.pr-review/pr-<N>-<YYYYMMDD-HHMMSS>-<pid>/
#     code-reviewer.log, qa-engineer.log   everything each reviewer printed
#     code-review.md, qa-review.md         the review drafts they posted
#     summary.txt                          PR head commit + one line per reviewer
# The .pr-review folder ignores itself (a .gitignore containing "*"), so it
# never shows up in `git status`. Set RALPH_PR_REVIEW_DIR to keep runs
# somewhere else.
#
# Exit status:
#   0  every reviewer that was started exited 0 AND posted its comment
#   1  a reviewer failed or posted nothing (or the arguments were wrong)
# Exit 0 means "ran and posted" — it is NOT an approval. The verdicts are in
# the summary (and in the PR comments): APPROVE, REQUEST_CHANGES, or unclear
# when the verdict line is anything other than exactly one of those two. Only comments written by the account
# running this script are counted, so a look-alike comment from someone else
# on a public repo cannot stand in for a review.
#
# Re-review: just run again after pushing fixes. The agents read their own
# prior comments and check whether previous feedback was addressed.
#
# If a reviewer failed: read its log (the summary gives the path), then re-run
# just that one with the `code` / `qa` filter.

set -euo pipefail

# --- Resolve PR number ---
PR_NUMBER="${1:-}"
if [ -z "$PR_NUMBER" ]; then
  PR_NUMBER=$(gh pr view --json number -q .number 2>/dev/null || true)
fi

if [ -z "$PR_NUMBER" ]; then
  echo "Error: No PR found for the current branch."
  echo "Usage: bash scripts/ralph/pr-review.sh <PR_NUMBER> [code|qa]"
  exit 1
fi

# --- Which reviewers ---
AGENT_FILTER="${2:-all}"
case "$AGENT_FILTER" in
  all|code|qa) ;;
  *)
    echo "Error: unknown reviewer '$AGENT_FILTER'."
    echo "Usage: bash scripts/ralph/pr-review.sh <PR_NUMBER> [code|qa]"
    exit 1
    ;;
esac

# --- Verify PR exists ---
PR_TITLE=$(gh pr view "$PR_NUMBER" --json title -q .title 2>/dev/null || true)
if [ -z "$PR_TITLE" ]; then
  echo "Error: PR #$PR_NUMBER not found."
  exit 1
fi

# A branch name or URL also finds a PR; from here on use its number, which is
# what the folder names, the prompts and `gh pr comment` need.
PR_RESOLVED=$(gh pr view "$PR_NUMBER" --json number -q .number 2>/dev/null || true)
case "$PR_RESOLVED" in
  ''|*[!0-9]*)
    echo "Error: could not resolve '$PR_NUMBER' to a PR number."
    exit 1
    ;;
esac
PR_NUMBER="$PR_RESOLVED"

# --- Helpers ---

# The PR's current head commit.
pr_head() {
  gh pr view "$PR_NUMBER" --json headRefOid -q .headRefOid 2>/dev/null || echo "unknown"
}

# Only comments written by the account running this script count as reviews.
# On a public repo anyone can post a comment that starts with "## Code Review"
# and ends in "Verdict: APPROVE"; `viewerDidAuthor` keeps those out of both the
# "did it post?" check and the verdict.

# How many PR comments by this account start with the given heading.
# Prints "?" if gh fails.
count_posted() {
  local n
  if n=$(gh pr view "$PR_NUMBER" --json comments \
           -q "[.comments[] | select(.viewerDidAuthor == true) | select(.body | startswith(\"$1\"))] | length" 2>/dev/null) \
     && [ -n "$n" ]; then
    echo "$n"
  else
    echo "?"
  fi
}

# The verdict in the newest PR comment by this account that starts with the
# given heading. Strict on purpose, because the merge gate reads it: only a
# line that BEGINS with "Verdict:" (after markdown markers) counts, the last
# such line wins, and what follows must be exactly APPROVE or REQUEST CHANGES.
# Anything else ("NOT APPROVED", "APPROVE WITH CHANGES", an unfilled
# "APPROVE / REQUEST CHANGES") is reported as unclear, never as an approval.
latest_verdict() {
  local body line value
  body=$(gh pr view "$PR_NUMBER" --json comments \
           -q "[.comments[] | select(.viewerDidAuthor == true) | select(.body | startswith(\"$1\"))] | last | .body" 2>/dev/null || true)
  line=$(printf '%s\n' "$body" | tr -d '\r' | grep -i -E '^[[:space:]#>*_`-]*verdict:' | tail -1 || true)
  value=$(printf '%s' "$line" \
    | sed -E 's/^[^:]*:[[:space:]]*//; s/[*_`]//g; s/^[[:space:]]+//; s/[[:space:]]+$//; s/[.!]+$//; s/[[:space:]]+$//' \
    | tr -s ' ' | tr '[:lower:]' '[:upper:]')
  case "$value" in
    "APPROVE") echo "APPROVE" ;;
    "REQUEST CHANGES") echo "REQUEST_CHANGES" ;;
    *) echo "unclear" ;;
  esac
}

# --- Where this run's output is kept ---
REPO_ROOT=$(git rev-parse --show-toplevel 2>/dev/null || pwd)
KEEP_ROOT="${RALPH_PR_REVIEW_DIR:-$REPO_ROOT/scripts/ralph/.pr-review}"
RUN_DIR="$KEEP_ROOT/pr-$PR_NUMBER-$(date +%Y%m%d-%H%M%S)-$$"
mkdir -p "$RUN_DIR"
[ -f "$KEEP_ROOT/.gitignore" ] || echo '*' > "$KEEP_ROOT/.gitignore"
SUMMARY="$RUN_DIR/summary.txt"

# --- Temp dir for review drafts ---
# Each agent writes its draft markdown here, then pipes it to `gh pr comment
# --body-file`. The drafts are copied into the run folder before the trap
# cleans this dir up, so nothing is lost and nothing lands in the working tree.
TMP_DRAFT_DIR=$(mktemp -d -t "pr-review-${PR_NUMBER}-XXXXXX")
trap 'rm -rf "$TMP_DRAFT_DIR"' EXIT

HEAD_AT_START=$(pr_head)

echo "╔══════════════════════════════════════════════════╗"
echo "║  PR Review — #$PR_NUMBER"
echo "║  $PR_TITLE"
echo "╚══════════════════════════════════════════════════╝"
echo ""

# --- Build the review prompt ---
# The agents' instruction files (.claude/agents/*.md) define HOW to review.
# This prompt tells them WHAT to review and handles re-review context.
# Step 7 (draft path) is appended per-agent below so each gets a unique file.
REVIEW_PROMPT_BASE="Review PR #$PR_NUMBER.

Steps:
1. Run: gh pr diff $PR_NUMBER
2. Run: gh pr view $PR_NUMBER --json title,body,files
3. Run: gh api repos/{owner}/{repo}/pulls/$PR_NUMBER/comments --paginate
   AND: gh pr view $PR_NUMBER --comments
   to check for any prior review comments.
4. If you find prior review comments from a Code Review or QA Review:
   - This is a RE-REVIEW. Read the prior feedback carefully.
   - Check the current diff to see if each prior issue was addressed.
   - In your new comment, reference prior issues: 'Previously flagged X — RESOLVED' or 'Previously flagged X — STILL PRESENT'.
   - Also flag any NEW issues introduced by the fixes."

# --- Launch agents ---
NAMES=()
PIDS=()
HEADINGS=()
BEFORE=()

# launch <agent name> <label> <comment heading> <draft file name>
launch() {
  local draft="$TMP_DRAFT_DIR/$4"
  local prompt="$REVIEW_PROMPT_BASE
5. Read the project files specified in your instruction file for context.
6. Complete your full review checklist.
7. Post your review as a PR comment: write your full review markdown to '$draft' first, then run \`gh pr comment $PR_NUMBER --body-file '$draft'\`. Writing to a file first avoids shell escaping issues with the long markdown body. The file path is provided by the launcher; do not write reviews to the repo working tree. Your comment must start with the heading line from your instruction file ('$3'). Its verdict line must read exactly '### Verdict: APPROVE' or '### Verdict: REQUEST CHANGES', with nothing else on that line; put any explanation on the lines after it."
  echo "→ Starting $2..."
  BEFORE+=("$(count_posted "$3")")
  claude --agent "$1" -p "$prompt" > "$RUN_DIR/$1.log" 2>&1 &
  PIDS+=($!)
  NAMES+=("$1")
  HEADINGS+=("$3")
}

if [ "$AGENT_FILTER" = "all" ] || [ "$AGENT_FILTER" = "code" ]; then
  launch code-reviewer "Code Reviewer" "## Code Review" code-review.md
fi

if [ "$AGENT_FILTER" = "all" ] || [ "$AGENT_FILTER" = "qa" ]; then
  launch qa-engineer "QA Engineer" "## QA Review" qa-review.md
fi

echo ""
echo "Reviewers running in parallel. Waiting for them to finish..."
echo "(Reviews will appear as comments on PR #$PR_NUMBER)"
echo "(Output is kept in $RUN_DIR)"
echo ""

# --- Wait for all agents, recording what each one actually did ---
{
  echo "pr: $PR_NUMBER"
  echo "head_at_start: $HEAD_AT_START"
} > "$SUMMARY"

FAILED=0
FAILED_NAMES=()
i=0
while [ "$i" -lt "${#PIDS[@]}" ]; do
  NAME="${NAMES[$i]}"
  if wait "${PIDS[$i]}"; then RC=0; else RC=$?; fi

  AFTER=$(count_posted "${HEADINGS[$i]}")
  if [ "${BEFORE[$i]}" = "?" ] || [ "$AFTER" = "?" ]; then
    POSTED="unknown"
    VERDICT="unknown"
  elif [ "$AFTER" -gt "${BEFORE[$i]}" ]; then
    POSTED="yes"
    VERDICT=$(latest_verdict "${HEADINGS[$i]}")
  else
    POSTED="no"
    VERDICT="none"
  fi

  echo "$NAME: exit=$RC posted=$POSTED verdict=$VERDICT log=$RUN_DIR/$NAME.log" >> "$SUMMARY"

  if [ "$RC" -ne 0 ] || [ "$POSTED" != "yes" ]; then
    FAILED=$((FAILED + 1))
    FAILED_NAMES+=("$NAME")
  fi
  i=$((i + 1))
done

echo "head_at_finish: $(pr_head)" >> "$SUMMARY"
cp "$TMP_DRAFT_DIR"/*.md "$RUN_DIR"/ 2>/dev/null || true

# --- Report ---
echo "── Summary ($SUMMARY) ──"
cat "$SUMMARY"
echo ""

if [ "$FAILED" -eq 0 ]; then
  echo "✓ Every reviewer ran and posted. The verdicts are above — exit 0 is not an approval."
  exit 0
fi

echo "⚠ $FAILED reviewer(s) failed or posted nothing."
for NAME in "${FAILED_NAMES[@]}"; do
  echo ""
  echo "── last 20 lines of $RUN_DIR/$NAME.log ──"
  tail -20 "$RUN_DIR/$NAME.log" 2>/dev/null || echo "(no log)"
done
echo ""
echo "Re-run only the failed one: bash scripts/ralph/pr-review.sh $PR_NUMBER code|qa"
exit 1
