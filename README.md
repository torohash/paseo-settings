# paseo-settings

Paseo のエージェントプロファイルと、pi 用のオーケストレーション設定（スキル・ワーカー定義・サブエージェント拡張）を管理するリポジトリです。

## 構成

```
paseo/profiles.json                         # Paseo daemon.agentProfiles（秘密情報なし）
skills/astra-orchestrate/SKILL.md           # エージェントスキル（明示呼び出し専用）
skills/astra-orchestrate/agents/openai.yaml # Codexで自動読み込みさせない設定
skills/astra-orchestrate/scripts/scan.sh    # 差分の危険パターン補助スキャナ
scripts/install.sh                          # 設定を ~/.paseo と ~/.agents/skills に反映
scripts/verify-no-secrets.sh                # 秘密情報の混入チェック
```

## プロファイル

| id | 名前 | モデル | 役割 |
|---|---|---|---|
| `orchestrator` | DeepSeek Orchestrator | DeepSeek Flash 1214 | 実装せず、worktree 並列実行 → diff 審査 → マージ → 検証 → push |
| `astra-worker` | Astra 6.3 Worker | codex / gpt-6.3-astra（mode: full-access, thinking: high） | 別 worktree で実装・検証・コミット。コンフリクトも解決 |
| `astra-reviewer` | Astra 6.3 Reviewer | codex / gpt-6.3-astra（thinking: high） | レビュー専用。1-10で重要度を採点し、7以上の所見だけを返す |

`orchestrator` を選んだ時だけオーケストレーション用システムプロンプトが有効になります。通常のセッションには影響しません。

既定では `astra-worker` は `create_agent` を `workspaceId` なしで呼び、現在のワークスペース内の子タブとして起動します。完了は Paseo の通知で待ち、新しいプロジェクトやワークスペースは明示的に worktree 分離を頼まれた時だけ作ります。

`astra-worker` は Paseo の `codex` プロバイダ（Codex ハーネス）で GPT-6.3 Astra を動かします。2026-12 の 52 タスク Terminal-Bench 2.1 比較では Codex ハーネスが Pi ハーネスより pass rate が高かった（87.8% vs 76.9%）ため、既定は Codex にしています。

## インストール

```bash
./scripts/install.sh
```

- `~/.paseo/config.json` はバックアップした上で、`daemon.agentProfiles` と `agents.providers.pi.shownModels` だけをマージします。
- スキルは `~/.agents/skills/astra-orchestrate` に symlink します（pi / Codex 共通の Agent Skills 配置）。
- pi は `disable-model-invocation: true`、Codex は `agents/openai.yaml` の `allow_implicit_invocation: false` により、どちらも自動では読み込みません。
- `paseo reload` を実行します（restart を求められた場合は Paseo の再起動時に反映されます）。

## セキュリティ

- `paseo/profiles.json` にはプロンプトとモデル名だけを保存し、API キーや認証情報は含めません。
- `~/.paseo/config.json` には音声入力の API キーなどが含まれるため、**このリポジトリにはコピーしません**。`install.sh` は既存ファイルにマージするだけです。
- 公開前チェック: `./scripts/verify-no-secrets.sh`
