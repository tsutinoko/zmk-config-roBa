#!/usr/bin/env bash
# ローカルビルド用スクリプト。
#
# 使い方:
#   ./scripts/build.sh              # TARGETSを全部ビルド
#   ./scripts/build.sh left         # 名前を指定してビルド
#   ./scripts/build.sh -p left      # -p: pristine(ビルドディレクトリを作り直す)
#
# 成果物は out/<name>.uf2 に出力されます。
set -euo pipefail

# ▼ ここを自分のキーボードに合わせて編集する  "名前|ボード|シールド"
#   書式: "名前|ボード|シールド|スニペット(省略可)"
TARGETS=(
  "roBa_R|seeeduino_xiao_ble|roBa_R|studio-rpc-usb-uart"
  "roBa_L|seeeduino_xiao_ble|roBa_L"
  "settings_reset|seeeduino_xiao_ble|settings_reset"
)
# ▲ ここまで

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

# west workspaceが未取得なら先にセットアップする
if [ ! -d .west ] || [ ! -d zephyr ] || [ ! -d zmk ]; then
  echo "west workspaceが見つからないため setup.sh を実行します"
  bash "$ROOT/scripts/setup.sh"
fi

# Zephyrの登録(~/.cmake)。何度実行しても問題ない
west zephyr-export > /dev/null

PRISTINE=""
if [ "${1:-}" = "-p" ]; then
  PRISTINE="-p"
  shift
fi
WANTED=("$@")

# local-modules/ 以下のZephyrモジュール(zephyr/module.ymlを持つもの)を自動で追加
EXTRA_MODULES=""
for m in local-modules/*/; do
  [ -f "${m}zephyr/module.yml" ] || continue
  EXTRA_MODULES+="${EXTRA_MODULES:+;}${ROOT}/${m%/}"
done

mkdir -p out

for target in "${TARGETS[@]}"; do
  IFS='|' read -r name board shield snippet <<< "$target"

  if [ ${#WANTED[@]} -gt 0 ]; then
    match=0
    for w in "${WANTED[@]}"; do [ "$w" = "$name" ] && match=1; done
    [ $match -eq 1 ] || continue
  fi

  echo "=== Building: $name (board=$board, shield=$shield) ==="
  west build ${PRISTINE:+$PRISTINE} -s zmk/app -d "build/$name" -b "$board" \
    ${snippet:+-S "$snippet"} -- \
    -DSHIELD="$shield" \
    -DZMK_CONFIG="$ROOT/config" \
    -DBOARD_ROOT="$ROOT" \
    ${EXTRA_MODULES:+-DZMK_EXTRA_MODULES="$EXTRA_MODULES"}

  cp "build/$name/zephyr/zmk.uf2" "out/$name.uf2"
  echo "-> out/$name.uf2"
done
