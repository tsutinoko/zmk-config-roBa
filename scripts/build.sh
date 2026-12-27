#!/usr/bin/env bash
# roBa ローカルビルド用スクリプト (devcontainer 内で実行する)
#
# 使い方:
#   ./scripts/build.sh              # 右手と左手の両方をビルド
#   ./scripts/build.sh right        # 右手だけ
#   ./scripts/build.sh left         # 左手だけ
#   ./scripts/build.sh reset        # 設定リセット用 (settings_reset.uf2) 左右共通
#   ./scripts/build.sh right -q     # 右手だけ、pristine(-p)なし(速いが設定変更が反映されないことがある)
#
# 完成した uf2 は <リポジトリ>/firmware/ にコピーされる。
# モジュール(zmk-pmw3610-driver, zmk-inertial-scroll)は west.yml 経由で取得済みの前提。

set -euo pipefail

# このスクリプトは <リポジトリ>/scripts/build.sh に置く想定
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
ZMK_DIR="${ROOT}/zmk"
OUT_DIR="${ROOT}/firmware"
BOARD="seeeduino_xiao_ble"

TARGET="all"
PRISTINE="-p"

for arg in "$@"; do
  case "$arg" in
    right|left|all|reset) TARGET="$arg" ;;
    -q|--quick)     PRISTINE="" ;;
    -h|--help)
      sed -n '2,12p' "${BASH_SOURCE[0]}"
      exit 0
      ;;
    *)
      echo "不明な引数: $arg (right | left | all | reset | -q)" >&2
      exit 1
      ;;
  esac
done

if [ ! -d "${ZMK_DIR}/app" ]; then
  echo "ZMK本体が見つかりません: ${ZMK_DIR}" >&2
  echo "先に次を実行してください: cd ${ROOT} && west update" >&2
  exit 1
fi

mkdir -p "${OUT_DIR}"
cd "${ZMK_DIR}"

# --- local-modules/ の自動読み込み ---
# zephyr/module.yml を持つものを ZMK_EXTRA_MODULES に追加する。
# 名前が west.yml のプロジェクト名と同じなら、west側を除外してローカルを優先する。
LOCAL_DIR="${ROOT}/local-modules"
EXTRA_MODULES=""
LOCAL_NAMES=()
ZEPHYR_MODULES_ARG=()

if [ -d "${LOCAL_DIR}" ]; then
  for m in "${LOCAL_DIR}"/*/; do
    [ -f "${m}zephyr/module.yml" ] || continue
    EXTRA_MODULES+="${EXTRA_MODULES:+;}${m%/}"
    LOCAL_NAMES+=("$(basename "${m%/}")")
  done
fi

if [ ${#LOCAL_NAMES[@]} -gt 0 ]; then
  WEST_MODULES=""
  OVERRIDDEN=()
  while IFS='|' read -r pname ppath; do
    skip=0
    for n in "${LOCAL_NAMES[@]}"; do
      if [ "$n" = "$pname" ]; then skip=1; OVERRIDDEN+=("$pname"); fi
    done
    [ $skip -eq 0 ] && WEST_MODULES+="${WEST_MODULES:+;}${ppath}"
  done < <(west list -f '{name}|{abspath}')

  if [ ${#OVERRIDDEN[@]} -gt 0 ]; then
    ZEPHYR_MODULES_ARG=(-DZEPHYR_MODULES="${WEST_MODULES}")
    echo "local-modules で上書き: ${OVERRIDDEN[*]}"
  fi
fi

# build <right|left>
build() {
  local side="$1" shield out_name
  case "$side" in
    right) shield="roBa_R"; out_name="roBa_R.uf2" ;;
    left)  shield="roBa_L"; out_name="roBa_L.uf2" ;;
  esac

  echo "=== ${shield} をビルド ==="
  # shellcheck disable=SC2086  # PRISTINE は空のことがあるので引用符を付けない
  west build ${PRISTINE} -s app -d "build/${side}" -b "${BOARD}" -- \
    -DZMK_CONFIG="${ROOT}/config" \
    -DBOARD_ROOT="${ROOT}" \
    -DSHIELD="${shield}" \
    ${EXTRA_MODULES:+-DZMK_EXTRA_MODULES="${EXTRA_MODULES}"} \
    ${ZEPHYR_MODULES_ARG[@]+"${ZEPHYR_MODULES_ARG[@]}"}

  cp "build/${side}/zephyr/zmk.uf2" "${OUT_DIR}/${out_name}"
  echo "=> ${OUT_DIR}/${out_name}"
}

# 設定リセット用ファームウェア(左右共通)
build_reset() {
  echo "=== settings_reset をビルド ==="
  # shellcheck disable=SC2086
  west build ${PRISTINE} -s app -d build/reset -b "${BOARD}" -- \
    -DBOARD_ROOT="${ROOT}" \
    -DSHIELD=settings_reset

  cp "build/reset/zephyr/zmk.uf2" "${OUT_DIR}/settings_reset.uf2"
  echo "=> ${OUT_DIR}/settings_reset.uf2"
}

case "$TARGET" in
  reset) build_reset ;;
  right) build right ;;
  left)  build left ;;
  all)   build right; build left ;;
esac

echo
echo "完了。firmware/ の uf2 をブートローダーのドライブに書き込んでください。"
