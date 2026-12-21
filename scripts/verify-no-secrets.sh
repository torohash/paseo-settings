#!/usr/bin/env bash
# Fail if any tracked/working file in this repo looks like it contains a secret.
set -euo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$repo_root"

patterns=(
  'sk-[A-Za-z0-9_-]{16,}'
  'gho_[A-Za-z0-9]{20,}'
  'ghp_[A-Za-z0-9]{20,}'
  'github_pat_[A-Za-z0-9_]{20,}'
  'AKIA[0-9A-Z]{16}'
  '-----BEGIN [A-Z ]*PRIVATE KEY-----'
  '(api[_-]?key|apikey|secret|password|passwd|access[_-]?token|auth[_-]?token)[[:space:]]*[:=][[:space:]]*["'"'"'][^"'"'"']{8,}'
  'Bearer [A-Za-z0-9._-]{20,}'
  'xox[baprs]-[A-Za-z0-9-]{10,}'
)

found=0
for pat in "${patterns[@]}"; do
  if grep -rInE --exclude-dir=.git --exclude=verify-no-secrets.sh -- "$pat" .; then
    echo "SECRET PATTERN MATCH: $pat" >&2
    found=1
  fi
done

if (( found )); then
  echo "Secret-like content found. Do not publish." >&2
  exit 1
fi

echo "No secret-like patterns found."
