#!/bin/bash
# Start the box's coding agent on one GitHub issue, as a prized task.
# Needs: BOX, REPO (owner/name), ISSUE (number), GH_TOKEN (read the issue, comment), a signed-in prized CLI.
# Optional: AGENT (default claude), AGENT_ARGS (default: run without permission prompts, it is unattended).
set -euo pipefail
: "${BOX:?}" "${REPO:?}" "${ISSUE:?}"
NAME="issue-$ISSUE"

TITLE=$(gh issue view "$ISSUE" -R "$REPO" --json title -q .title)
BODY=$(gh issue view "$ISSUE" -R "$REPO" --json body -q .body)
PROMPT="You are this team's coding agent, working GitHub issue #$ISSUE of $REPO in this git worktree
(branch task/$NAME). The project's virtualenv is .venv in this folder.

Do what the issue asks, and only that. Add or update tests where it makes sense. Run
.venv/bin/python -m pytest -q until it passes. Commit (subject line, a blank line, then a short
plain summary of what you changed and how you checked it, ending with \"Closes #$ISSUE\").
Then run: git push -u origin HEAD. A pull request opens by itself from that push. Stop after the push.

--- issue #$ISSUE: $TITLE ---
$BODY
--- end of issue ---"

# shellcheck disable=SC2086
prized task new "$NAME" --box "$BOX" --branch "task/$NAME" --agent "${AGENT:-claude}" \
  -- ${AGENT_ARGS:---dangerously-skip-permissions} "$PROMPT"

gh issue comment "$ISSUE" -R "$REPO" --body "The agent on the box \`$BOX\` is working on this as \`prized task $NAME\`. A pull request opens when it pushes." >/dev/null || true
