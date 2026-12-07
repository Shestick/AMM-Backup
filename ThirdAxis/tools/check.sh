#!/usr/bin/env bash
# Compile-check Third Axis with the AIR SDK compiler (no FLA needed): syntax and strict-mode type errors.
# Does NOT check FLA-side assets. Usage: bash ThirdAxis/tools/check.sh
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SDK="${AIR_SDK:-/c/Users/danil/sdks/AIRSDK_51.4.1}"
JAVA="/c/Program Files/Adobe/Adobe Animate 2024/jre/bin/java.exe"
OUT="${TMPDIR:-${TEMP:-/tmp}}/thirdaxis-check"
mkdir -p "$OUT"
w() { cygpath -w "$1"; }
"$JAVA" -Xmx512m -Dflexlib="$(w "$SDK/frameworks")" -jar "$(w "$SDK/lib/mxmlc-cli.jar")" \
  +configname=air -source-path+="$(w "$ROOT")" \
  -strict=true -warnings=true \
  -output="$(w "$OUT/check.swf")" \
  "$(w "$ROOT/${1:-ThirdAxis.as}")"
echo "CHECK OK"
