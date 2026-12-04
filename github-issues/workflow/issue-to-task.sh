#!/bin/bash
# Start the box's coding agent on one GitHub issue, as a prized task.
# Needs: BOX, REPO (owner/name), ISSUE (number), GH_TOKEN (read the issue, comment), a signed-in prized CLI.
# Optional: AGENT (default claude), AGENT_ARGS (default for claude: --dangerously-skip-permissions -p, i.e. no
# permission prompts and a one-shot run that exits when done, so the box can go back to sleep; an open
# interactive session kept the box awake in our test).
set -euo pipefail
: "${BOX:?}" "${REPO:?}" "${ISSUE:?}"
NAME="issue-$ISSUE"

TITLE=$(gh issue view "$ISSUE" -R "$REPO" --json title -q .title)
BODY=$(gh issue view "$ISSUE" -R "$REPO" --json body -q .body)
PROMPT="You are this team's coding agent, working GitHub issue #$ISSUE of $REPO in this git worktree
(branch task/$NAME). The project's virtualenv is .venv in this folder.

Do what the issue asks, and only that. Add or update tests where it makes sense. Run
.venv/bin/python -m pytest -q until your tests pass. A test that already fails before your change
and that the issue is not about is not yours: leave it failing, do not touch the code it tests,
and name it in your commit message. Commit (subject line, a blank line, then a short
plain summary of what you changed and how you checked it, ending with \"Closes #$ISSUE\").
Then run: git push -u origin HEAD. A pull request opens by itself from that push. Stop after the push.

--- issue #$ISSUE: $TITLE ---
$BODY
--- end of issue ---"

# The box's clone only knows what it last fetched: fetch (this wakes the box), then cut the task from
# the remote's main, not from whatever the box last had checked out.
DIR="${PRIZED_DIR:-code/${REPO#*/}}"
# flock: two labels at once otherwise race on the same ref ("cannot lock ref"), seen in our test.
prized exec "$BOX" --cwd "$DIR" -- flock /tmp/issue-to-task.fetch.lock git fetch -q origin
# shellcheck disable=SC2086
prized task new "$NAME" --box "$BOX" --from "origin/${BASE:-main}" --branch "task/$NAME" \
  --agent "${AGENT:-claude}" -- ${AGENT_ARGS:---dangerously-skip-permissions -p} "$PROMPT"

gh issue comment "$ISSUE" -R "$REPO" --body "The agent on the box \`$BOX\` is working on this as \`prized task $NAME\`. A pull request opens when it pushes." >/dev/null || true
