#!/usr/bin/env bash
# Sync forgejo (canonical, private) -> GitHub (public mirror) for izuru.
#
# The two histories intentionally differ: GitHub gets a single squashed
# root commit per sync, authored with the public noreply identity, so no
# private-forgejo metadata (author emails, pre-scrub commits) leaks. The
# tree is identical; only history differs. Force-push is therefore the
# normal path — the GitHub master is a generated mirror, never hand-edited.
#
# Usage: scripts/sync-github.sh [--dry-run]
# Env:   IZURU_SYNC_PUSH=1 required to actually push (default: dry-run).
set -euo pipefail

cd "$(git rev-parse --show-toplevel)"
git fetch -q origin
git fetch -q github

src_tree=$(git rev-parse origin/master^{tree})
dst_tree=$(git rev-parse github/master^{tree})
if [ "$src_tree" = "$dst_tree" ]; then
  echo "in sync: trees identical (${src_tree:0:12})"
  exit 0
fi

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
git clone -q --no-hardlinks . "$tmp/mirror"
cd "$tmp/mirror"
git checkout -q -B master origin/master
git checkout -q --orphan github-main
git add -A
GIT_AUTHOR_NAME="RMS" GIT_AUTHOR_EMAIL="9169831+remusa@users.noreply.github.com" \
GIT_COMMITTER_NAME="RMS" GIT_COMMITTER_EMAIL="9169831+remusa@users.noreply.github.com" \
  git commit -q -m "feat: izuru — Pomodoro timer in Blood backed by Kan (spike)" \
    -m "Mirror of rms/izuru@forgejo (squashed, scrubbed). See SPIKE_REPORT.md."
git branch -D master
git branch -m github-main master

echo "forgejo tree: ${src_tree:0:12}  github tree: ${dst_tree:0:12}  new mirror commit: $(git rev-parse --short HEAD)"
if [ "${IZURU_SYNC_PUSH:-}" = "1" ]; then
  git push -q --force https://github.com/remusa/izuru.git master
  echo "pushed to https://github.com/remusa/izuru (master, force — mirror rewrite)"
else
  echo "dry-run: would force-push mirror commit to GitHub. Re-run with IZURU_SYNC_PUSH=1."
fi
