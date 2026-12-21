# paseo-settings

Paseo のエージェントプロファイルと、pi 用のオーケストレーション設定（ワーカー定義・サブエージェント拡張）を管理するリポジトリです。

## 構成

```
paseo/profiles.json                         # Paseo daemon.agentProfiles（秘密情報なし）
scripts/install.sh                          # 設定を ~/.paseo と ~/.agents/skills に反映
scripts/verify-no-secrets.sh                # 秘密情報の混入チェック
```

## プロファイル

| id | 名前 | モデル | 役割 |
|---|---|---|---|
| `orchestrator` | DeepSeek Orchestrator | DeepSeek Flash 1214 Ultra-fast | 実装せず、worktree 並列実行 → diff 審査 → マージ → 検証 → push |
| `astra-worker` | Astra 6.3 Worker | codex / gpt-6.3-astra（mode: full-access, thinking: high） | 別 worktree で実装・検証・コミット。コンフリクトも解決 |
| `astra-reviewer` | Astra 6.3 Reviewer | codex / gpt-6.3-astra（thinking: high） | レビュー専用。1-10で重要度を採点し、7以上の所見だけを返す |

`orchestrator` を選んだ時だけオーケストレーション用システムプロンプトが有効になります。通常のセッションには影響しません。

`orchestrator` はタスク用の worktree で `astra-worker` を起動し、完了後に同じ worktree で `astra-reviewer` を起動します。どちらも attached subagent として Paseo の完了通知を待ちます。推論レベルは通常 `high` で、実装・レビューごとに `create_agent` の `settings.thinkingOptionId` を指定します。

`astra-worker` は Paseo の `codex` プロバイダ（Codex ハーネス）で GPT-6.3 Astra を動かします。2026-12 の 52 タスク Terminal-Bench 2.1 比較では Codex ハーネスが Pi ハーネスより pass rate が高かった（87.8% vs 76.9%）ため、既定は Codex にしています。

## インストール

```bash
./scripts/install.sh
```

- `~/.paseo/config.json` はバックアップした上で、`daemon.agentProfiles` と `agents.providers.pi.shownModels` だけをマージします。
- `paseo reload` を実行します（restart を求められた場合は Paseo の再起動時に反映されます）。

## セキュリティ

- `paseo/profiles.json` にはプロンプトとモデル名だけを保存し、API キーや認証情報は含めません。
- `~/.paseo/config.json` には音声入力の API キーなどが含まれるため、**このリポジトリにはコピーしません**。`install.sh` は既存ファイルにマージするだけです。
- 公開前チェック: `./scripts/verify-no-secrets.sh`
