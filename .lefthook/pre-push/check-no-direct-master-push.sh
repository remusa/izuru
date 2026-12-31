#!/usr/bin/env bash
# Refuse to push commits straight to master.
#
# Why: master is a pure integration ref in every repo that consumes these guards and every
# change arrives via a rebase-merged pull request. That policy was documented but nothing
# enforced it locally, and the server does not enforce it either — `apply_to_admins` is
# false and the push whitelist is ["rms"], so a direct push physically succeeds. On
# 2026-11-28 a session pushed two docs commits to master directly, citing the docs
# auto-commit scope as if it covered the *transport* as well as the commit type. It does
# not: the auto-commit scope says a docs commit needs no approval to be *created*, not that
# it may skip review.
#
# check-push-linear.sh sits beside this and only bans merge commits. That is a different
# rule (shape of history), so this is a separate script rather than a third branch inside
# it — one guard, one reason, one message.
#
# The fix is always a PR. Drag-free recipe (owner/repo and secrets path are yours —
# the homelab form is shown, where the token lives in sops at secrets.yaml):
#
#   TOKEN=$(sops -d --extract '["forgejo"]["agent_api_token"]' secrets.yaml)
#   curl -s -X POST -H "Authorization: token $TOKEN" -H "Content-Type: application/json" \
#     -d '{"head":"<branch>","base":"master","title":"…"}' \
#     https://forgejo.home.arpa/api/v1/repos/<owner>/<repo>/pulls
#   curl -s -X POST -H "Authorization: token $TOKEN" -H "Content-Type: application/json" \
#     -d '{"Do":"rebase","delete_branch_after_merge":true}' \
#     https://forgejo.home.arpa/api/v1/repos/<owner>/<repo>/pulls/<N>/merge
#
# Escape hatch — a genuine emergency (the documented `Emergency-Bypass` case, or the
# one-off `c055c02f` rewrite). Put this in the body of the tip commit being pushed:
#
#   Allow-Direct-Master: <reason>
#
# Self-test (from an estate-guards checkout):
#   bash .lefthook/pre-push/check-no-direct-master-push.sh --self-test

set -uo pipefail

MR="🛑"

# Decide one pushed ref. Args: <local_ref> <local_sha> <remote_ref> <remote_sha>
# Exit 0 = allow, 1 = refuse. Prints the reason on refuse.
decide() {
  local local_ref="$1" local_sha="$2" remote_ref="$3" remote_sha="$4"

  # Only master matters. Feature branches may be pushed, forced, and deleted freely.
  [ "$remote_ref" = "refs/heads/master" ] || return 0

  # Deleting master is strictly worse than pushing to it.
  if [ "$local_sha" = "0000000000000000000000000000000000000000" ]; then
    echo "$MR deleting master is not a valid push"
    return 1
  fi

  # Escape hatch, parsed from the tip commit of the thing being pushed.
  if git log -1 --format=%B "$local_sha" 2>/dev/null | grep -qi '^Allow-Direct-Master:'; then
    echo "⚠️  direct push to master allowed by Allow-Direct-Master in $local_sha" >&2
    return 0
  fi

  {
    echo "$MR refusing to push to master directly"
    echo
    echo "  local:  $local_ref ($local_sha)"
    echo "  remote: $remote_ref"
    echo
    echo "  master is a pure integration ref: every change arrives as a rebase-merged PR."
    echo "  The docs/chore/style auto-commit scope waives the *approval* for creating a"
    echo "  commit — not the PR, and not the push."
    echo
    echo "  Fix: put the commits on a branch, then open a PR:"
    echo "      git switch -c <type>/<scope>      # moves the commits off master"
    echo "      git push -u origin HEAD"
    echo "      # then the forgejo API recipe at the top of this script (in estate-guards)"
    echo
    echo "  Genuine emergency? Add a body line 'Allow-Direct-Master: <reason>' to the tip"
    echo "  commit and push again."
  } >&2
  return 1
}

self_test() {
  local tmp rc fails=0
  tmp=$(mktemp -d)
  # shellcheck disable=SC2064
  trap "rm -rf '$tmp'" RETURN
  git -C "$tmp" init -q
  git -C "$tmp" config user.email t@t; git -C "$tmp" config user.name t
  git -C "$tmp" commit -q --allow-empty -m "plain commit"
  local plain; plain=$(git -C "$tmp" rev-parse HEAD)
  git -C "$tmp" commit -q --allow-empty -m "emergency" -m "Allow-Direct-Master: pve down, docs only"
  local bypass; bypass=$(git -C "$tmp" rev-parse HEAD)

  # Run decide() against the fixture repo, swallowing its output.
  run_in() { ( cd "$tmp" && decide "$@" >/dev/null 2>&1 ); }

  check() { # <expect 0|1> <desc> <args...>
    local expect="$1" desc="$2"; shift 2
    run_in "$@"; rc=$?
    if [ "$rc" -ne "$expect" ]; then
      echo "FAIL: $desc (expected $expect, got $rc)"; fails=$((fails+1))
    else
      echo "ok:   $desc"
    fi
  }

  check 0 "feature branch pushed normally" refs/heads/feat/x "$plain" refs/heads/feat/x 0000000000000000000000000000000000000000
  check 0 "bypass trailer permits master"  refs/heads/master "$bypass" refs/heads/master 0000000000000000000000000000000000000000
  check 1 "plain commit to master refused" refs/heads/master "$plain" refs/heads/master 0000000000000000000000000000000000000000
  check 1 "HEAD:master refused"            HEAD              "$plain" refs/heads/master 0000000000000000000000000000000000000000
  check 1 "deleting master refused"        :master 0000000000000000000000000000000000000000 refs/heads/master "$plain"

  echo
  [ "$fails" -eq 0 ] && { echo "self-test: all 5 cases pass"; return 0; }
  echo "self-test: $fails case(s) FAILED"; return 1
}

if [ "${1:-}" = "--self-test" ]; then
  self_test; exit $?
fi

fail=0

if [ -t 0 ]; then
  # Interactive (run by hand): nothing was pushed, so there is nothing to judge.
  echo "check-no-direct-master-push: no push refs on stdin (run with --self-test to test)." >&2
  exit 0
fi

push_data=$(cat 2>/dev/null || true)
if [ -z "$push_data" ]; then
  # Fail open but NEVER silently — a guard that quietly passes is the failure mode this
  # repo already hit with lefthook v2 (see the note at the top of lefthook.yml).
  echo "⚠️  check-no-direct-master-push: no push refs on stdin, cannot check." >&2
  echo "    Verify by hand: git rev-parse --abbrev-ref HEAD   (should not be master)" >&2
  exit 0
fi

while read -r local_ref local_sha remote_ref remote_sha; do
  [ -z "${remote_ref:-}" ] && continue
  decide "$local_ref" "$local_sha" "$remote_ref" "${remote_sha:-}" || fail=1
done <<< "$push_data"

[ "$fail" -eq 0 ] || exit 1
exit 0
