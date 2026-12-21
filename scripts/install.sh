#!/usr/bin/env bash
# Install the Paseo agent profiles and cross-agent orchestration skill from this repo.
# Idempotent. Never copies secrets into the repo; only merges profiles into
# the existing ~/.paseo/config.json (which keeps its own secrets in place).
set -euo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
home_dir="${HOME:?}"
paseo_config="$home_dir/.paseo/config.json"
profiles_file="$repo_root/paseo/profiles.json"

if ! command -v jq >/dev/null 2>&1; then
  echo "jq is required" >&2
  exit 1
fi

# --- Paseo profiles -------------------------------------------------------
mkdir -p "$home_dir/.paseo"
if [[ -f "$paseo_config" ]]; then
  backup="$paseo_config.bak.$(date +%Y%m%d-%H%M%S)"
  cp -p "$paseo_config" "$backup"
  chmod 600 "$backup"
  echo "Backed up: $backup"
else
  echo '{"version":1,"daemon":{},"agents":{}}' > "$paseo_config"
  chmod 600 "$paseo_config"
fi

tmp="$(mktemp "$paseo_config.XXXXXX")"
trap 'rm -f "$tmp"' EXIT
jq --slurpfile profiles "$profiles_file" '
  .daemon = (.daemon // {}) |
  .daemon.agentProfiles = (
    ((.daemon.agentProfiles // []) | map(select(.id as $id | ($profiles[0] | map(.id) | index($id)) | not)))
    + $profiles[0]
  )
' "$paseo_config" > "$tmp"
chmod 600 "$tmp"
mv "$tmp" "$paseo_config"
trap - EXIT
echo "Merged profiles into $paseo_config"

if command -v paseo >/dev/null 2>&1; then
  paseo reload || true
fi

# --- Cross-agent skill (Agent Skills standard location) -------------------
# Pi and Codex both read ~/.agents/skills. The skill is explicit-only in both:
#   pi:    disable-model-invocation: true in SKILL.md
#   codex: agents/openai.yaml policy.allow_implicit_invocation: false
dst="$home_dir/.agents/skills/astra-orchestrate"
mkdir -p "$(dirname "$dst")"
rm -rf "$dst"
ln -s "$repo_root/skills/astra-orchestrate" "$dst"
echo "Linked: $dst -> $repo_root/skills/astra-orchestrate"

# Remove the old pi-only symlink if present.
legacy="$home_dir/.pi/agent/skills/astra-orchestrate"
if [[ -L "$legacy" ]]; then
  rm -f "$legacy"
  echo "Removed legacy symlink: $legacy"
fi

echo "Done. Restart pi and/or reload Paseo if prompted."
