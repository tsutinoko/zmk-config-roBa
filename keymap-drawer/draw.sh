#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."

C=keymap-drawer/config.yaml
keymap -c $C parse -z config/roBa.keymap > keymap-drawer/roBa.yaml.tmp
keymap -c $C draw keymap-drawer/roBa.yaml.tmp --dts-layout boards/shields/roBa/roBa.dtsi > keymap-drawer/roBa.svg.tmp
mv keymap-drawer/roBa.yaml.tmp keymap-drawer/roBa.yaml
mv keymap-drawer/roBa.svg.tmp keymap-drawer/roBa.svg