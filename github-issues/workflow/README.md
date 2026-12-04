# Label an issue, the agent on your sleeping box opens the pull request (GitHub Actions version)

Draft, not linked from the docs. The poller in `../prized_issues.py` needs a box that stays awake;
this version needs nothing running on the box between issues. Adding the `agent` label starts a
GitHub-hosted job that runs `prized task new` (CLI 0.21.14 or later): the box wakes, gets a git
worktree on branch `task/issue-N`, runs the repo's `.prized/setup.sh`, and starts its coding agent
on the issue. The agent pushes the branch when its tests pass, `task-pr.yml` opens the pull request,
and the box pauses itself when it has been idle for its auto-pause window.

| file | goes to | does |
| --- | --- | --- |
| `issue-to-task.yml` | `.github/workflows/` | on `issues: labeled` (label `agent`): install the CLI, sign in with the box's key, run the script |
| `issue-to-task.sh` | `.github/scripts/` | reads the issue, `prized task new issue-N --box $BOX --branch task/issue-N -- <agent args> "<issue>"`, comments on the issue |
| `task-pr.yml` | `.github/workflows/` | on a push to `task/issue-*`: opens the pull request with `Closes #N` and the agent's commit messages |
| `ci-on-push.example.yml` | your CI | run CI on `push` so the agent's branch gets a result without an "Approve and run" click |
| `setup.sh.example` | `.prized/setup.sh` | per-task environment (here a Python venv) |

The box holds only a deploy key for the one repository: it can push, not call GitHub's API, so the
job's own short-lived token opens the pull request.

## One-time setup

GitHub (repository settings):
1. Settings > Actions > General > Workflow permissions: tick "Allow GitHub Actions to create and approve pull requests".
2. Secret `PRIZED_TOKEN`: a Prized API key from the dashboard (API keys > New key > Custom, Boxes: Write, Boxes: Only some > this box). Variable `PRIZED_BOX`: the box's name.
3. A label named `agent`. Only people with write access can label, so only they can start a run.

The box (`prized ssh BOX`):
1. Auto-pause on (`prized box auto-pause BOX 30m`): the job wakes it.
2. The agent signed in: `prized agents link claude` (or `prized agents handoff claude`).
3. Unattended: Claude Code asks two questions a run can't answer. Answer them once:
   - trust the task folder: in `~/.claude.json`, `projects["/home/USER/tasks"].hasTrustDialogAccepted = true`
     (every task is under `~/tasks`; without it the agent waits at "Do you trust this folder?");
   - `"skipDangerousModePermissionPrompt": true` in `~/.claude/settings.json` (the script starts it with
     `--dangerously-skip-permissions`; set `AGENT_ARGS` to choose another mode).
4. A deploy key with write access for the repo (`ssh-keygen` on the box, add the .pub under Settings > Deploy keys), and the repo cloned into `~/code/REPO` with it.
5. A git identity: `git config --global user.name ...` and `user.email ...`.

The agent runs one-shot (`claude -p`) by default and exits when it has pushed: an open interactive
session kept the box awake past its auto-pause in testing. Set `AGENT_ARGS` for another agent or mode.
Several labels at once are fine: each issue gets its own task; the box-side `git fetch` is serialized
with `flock` because two at once raced on the same ref.

## Tested

Checked 2026-12-04 on a Nano box in Prized's own workspace with a scratch repository, every issue labeled
while the box was paused: label to pull request in 71 to 109 seconds, wake included, three labels at
once included. A fresh reviewer judged 5 of 5 pull requests mergeable as they stood with this version
(1 of 5 with the first version, whose agents also fixed an unrelated failing test). The GitHub-side
sign-in step was not run: an API key can only be made on the dashboard, so the job's last step was run
by hand with the same script and CLI.
