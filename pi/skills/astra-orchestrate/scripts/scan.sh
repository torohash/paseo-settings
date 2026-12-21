#!/usr/bin/env bash
# Advisory scanner: flags suspicious added lines in the working tree diff.
# Every hit must be reviewed by the orchestrator against the task requirements.
set -euo pipefail

repo_root=$(git rev-parse --show-toplevel 2>/dev/null) || {
  echo "Not inside a git repository." >&2
  exit 0
}
cd "$repo_root"

pattern='fallback|graceful|best[ -]?effort|workaround|bypass|stub|placeholder|TODO|FIXME|XXX|not[ _-]?implemented|unimplemented|未達|一旦|とりあえず|暫定|compat|legacy|skip|pass[[:space:]]*$|return[[:space:]]+(None|null|nil|undefined)[[:space:]]*$'

echo "== Added lines matching suspicious patterns =="
git diff -U0 -- . ':!*.lock' ':!package-lock.json' ':!pnpm-lock.yaml' ':!yarn.lock' \
  | grep -nE '^\+[^+]' \
  | grep -iE "$pattern" || echo "(no hits in tracked changes)"

echo
echo "== Untracked files (with suspicious hits) =="
mapfile -t untracked < <(git ls-files --others --exclude-standard)
if ((${#untracked[@]} == 0)); then
  echo "(none)"
else
  for f in "${untracked[@]}"; do
    echo "  $f"
    grep -niE "$pattern" -- "$f" | sed 's/^/    /' || true
  done
fi

echo
echo "== Changed file stats =="
git diff --stat -- . ':!*.lock' ':!package-lock.json' ':!pnpm-lock.yaml' ':!yarn.lock' || true
