#!/usr/bin/env bash
# Refuse a commit whose HEAD is `master`.
#
# Why (2026-12-04): a session edited a skill, committed it on local master in ~/.agents, and
# only then discovered that master is PR-only there. The push was refused by server-side
# branch protection, which left local master one commit ahead of origin. Nothing was lost,
# but that divergence is precisely the state that forces a reset/rebase decision in a
# shared checkout -- and the rules forbid taking that decision casually. Branch protection
# can only refuse the *push*; only a local hook can refuse the *commit*, so that the
# mistake never exists on disk at all.
#
# This is the commit-side counterpart of check-no-direct-master-push.sh. Both
# exist because they fail at different moments: this one stops the commit being created,
# that one stops a commit that already exists from reaching master.
#
# Not invoked by `git rebase`, `git cherry-pick` or `git merge` -- git runs pre-commit for
# `git commit` only -- so rebasing a branch onto master is unaffected, and the commits a
# rebase replays are not re-checked.
#
# Escape hatch, for the documented emergencies only (a master rewrite, a hotfix while the
# forge is down). Deliberate and visible, the same shape as TODO_SINK_ALLOW:
#
#   MASTER_COMMIT_ALLOW="<reason>" git commit -m "…"
#
# Self-test (from an estate-guards checkout):
#   bash .lefthook/pre-commit/check-no-commit-on-master.sh --self-test

set -uo pipefail

MR="🛑"

# Decide one commit. Args: <branch-name>. Exit 0 = allow, 1 = refuse.
decide() {
  local branch="$1"

  # Only master is protected. Feature branches commit freely, and a detached HEAD
  # (bisect, inspection, a detached worktree) is not a branch at all.
  [ "$branch" = "master" ] || return 0

  # Escape hatch. Printed rather than silent, so the reason survives in the terminal and
  # in any captured log.
  if [ -n "${MASTER_COMMIT_ALLOW:-}" ]; then
    echo "⚠️  commit on master allowed by MASTER_COMMIT_ALLOW: ${MASTER_COMMIT_ALLOW}" >&2
    return 0
  fi

  {
    echo "$MR refusing to commit on master -- master is a pure integration ref here."
    echo
    echo "  Every change arrives as a rebase-merged PR. Branch first:"
    echo "      git switch -c <type>/<scope>      # keeps this work, moves HEAD off master"
    echo
    echo "  Already committed by mistake? Only when the tree is clean and the commit is"
    echo "  yours alone:"
    echo "      git branch <type>/<scope>"
    echo "      git reset --hard origin/master"
    echo
    echo "  Genuine emergency: MASTER_COMMIT_ALLOW=\"<reason>\" git commit ..."
  } >&2
  return 1
}

self_test() {
  local rc fails=0
  check() { # <expect 0|1> <description> <branch> [allow-reason]
    local expect="$1" desc="$2" branch="$3" reason="${4:-}"
    ( MASTER_COMMIT_ALLOW="$reason" decide "$branch" >/dev/null 2>&1 ); rc=$?
    if [ "$rc" -ne "$expect" ]; then
      echo "FAIL: $desc (expected $expect, got $rc)"; fails=$((fails + 1))
    else
      echo "ok:   $desc"
    fi
  }

  check 0 "feature branch commits normally"         "fix/x"
  check 0 "detached HEAD is not a branch"           ""
  check 0 "escape hatch with a reason"              "master" "forge down, docs only"
  check 1 "empty escape hatch is not a reason"      "master" ""
  check 1 "commit on master refused"                "master"

  echo
  [ "$fails" -eq 0 ] && { echo "self-test: all 5 cases pass"; return 0; }
  echo "self-test: $fails case(s) FAILED"; return 1
}

if [ "${1:-}" = "--self-test" ]; then
  self_test; exit $?
fi

branch=$(git symbolic-ref --short -q HEAD 2>/dev/null || true)
decide "$branch" || exit 1
exit 0
