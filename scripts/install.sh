#!/usr/bin/env bash
# Install the Paseo agent profiles and pi orchestration files from this repo.
# Idempotent. Never copies secrets into the repo; only merges profiles into
# the existing ~/.paseo/config.json (which keeps its own secrets in place).
set -euo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
home_dir="${HOME:?}"
paseo_config="$home_dir/.paseo/config.json"
profiles_file="$repo_root/paseo/profiles.json"
astra_model="openai-codex/gpt-6.3-astra"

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
jq --slurpfile profiles "$profiles_file" \
  --arg astra "$astra_model" '
  .daemon = (.daemon // {}) |
  .daemon.agentProfiles = (
    ((.daemon.agentProfiles // []) | map(select(.id as $id | ($profiles[0] | map(.id) | index($id)) | not)))
    + $profiles[0]
  ) |
  .agents = (.agents // {}) |
  .agents.providers = (.agents.providers // {}) |
  .agents.providers.pi = (.agents.providers.pi // {}) |
  .agents.providers.pi.shownModels = (
    ((.agents.providers.pi.shownModels // []) + [$astra]) | unique
  )
' "$paseo_config" > "$tmp"
chmod 600 "$tmp"
mv "$tmp" "$paseo_config"
trap - EXIT
echo "Merged profiles into $paseo_config"

if command -v paseo >/dev/null 2>&1; then
  paseo reload || true
fi

# --- pi files (symlinked so this repo is the source of truth) ------------
link_path() {
  local src="$1" dst="$2"
  mkdir -p "$(dirname "$dst")"
  rm -rf "$dst"
  ln -s "$src" "$dst"
  echo "Linked: $dst -> $src"
}

link_path "$repo_root/pi/skills/astra-orchestrate" "$home_dir/.pi/agent/skills/astra-orchestrate"
link_path "$repo_root/pi/agents/astra-worker.md" "$home_dir/.pi/agent/agents/astra-worker.md"
link_path "$repo_root/pi/extensions/subagent" "$home_dir/.pi/agent/extensions/subagent"

echo "Done. Restart pi and/or reload Paseo if prompted."
