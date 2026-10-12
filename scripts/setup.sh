#!/usr/bin/env bash
# west workspaceの初期化とZMK本体・依存モジュールの取得。
# Dev Container作成時に自動実行される。手動で再実行(依存の更新)もOK。
set -euo pipefail
cd "$(dirname "$0")/.."

if [ ! -d .west ]; then
  west init -l config
fi

west update
west zephyr-export

echo "セットアップ完了。ビルドは ./scripts/build.sh で実行できます。"
