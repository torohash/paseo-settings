# paseo-settings

Paseo のエージェントプロファイルと、pi 用のオーケストレーション設定（スキル・ワーカー定義・サブエージェント拡張）を管理するリポジトリです。

## 構成

```
paseo/profiles.json                         # Paseo daemon.agentProfiles（秘密情報なし）
pi/agents/astra-worker.md                   # 実装ワーカー定義（pi 単体実行時のフォールバック）
pi/skills/astra-orchestrate/SKILL.md        # コマンド専用オーケストレーションスキル
pi/skills/astra-orchestrate/scripts/scan.sh # 差分の危険パターン補助スキャナ
pi/extensions/subagent/                     # pi 同梱サブエージェント拡張（フォールバック用）
scripts/install.sh                          # 設定を ~/.paseo と ~/.pi に反映
scripts/verify-no-secrets.sh                # 秘密情報の混入チェック
```

## プロファイル

| id | 名前 | モデル | 役割 |
|---|---|---|---|
| `orchestrator` | DeepSeek Orchestrator | DeepSeek Flash 1214 | 実装せず、worktree 並列実行 → diff 審査 → マージ → 検証 → push |
| `astra-worker` | Astra 6.3 Worker | gpt-6.3-astra | 別 worktree で実装・検証・コミット。コンフリクトも解決 |

`orchestrator` を選んだ時だけオーケストレーション用システムプロンプトが有効になります。通常のセッションには影響しません。

## インストール

```bash
./scripts/install.sh
```

- `~/.paseo/config.json` はバックアップした上で、`daemon.agentProfiles` と `agents.providers.pi.shownModels` だけをマージします。
- `~/.pi/agent/` の対象ファイルはこのリポジトリへの symlink に置き換わります。
- `paseo reload` を実行します（restart を求められた場合は Paseo の再起動時に反映されます）。

## セキュリティ

- `paseo/profiles.json` にはプロンプトとモデル名だけを保存し、API キーや認証情報は含めません。
- `~/.paseo/config.json` には音声入力の API キーなどが含まれるため、**このリポジトリにはコピーしません**。`install.sh` は既存ファイルにマージするだけです。
- 公開前チェック: `./scripts/verify-no-secrets.sh`
