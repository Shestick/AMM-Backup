#!/usr/bin/env bash
# Renders the level from fixed poses into PNGs (see tools/snapshot/Snapshot.as). Usage: bash ThirdAxis/tools/snapshot.sh OUT_DIR
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SDK="${AIR_SDK:-/c/Users/danil/sdks/AIRSDK_51.4.1}"
JAVA="/c/Program Files/Adobe/Adobe Animate 2024/jre/bin/java.exe"
OUT="$(mkdir -p "$1" && cd "$1" && pwd)"
w() { cygpath -w "$1"; }
"$JAVA" -Xmx512m -Dflexlib="$(w "$SDK/frameworks")" -jar "$(w "$SDK/lib/mxmlc-cli.jar")" \
  +configname=air -source-path+="$(w "$ROOT")" -source-path+="$(w "$ROOT/tools/snapshot")" \
  -strict=true -output="$(w "$OUT/Snapshot.swf")" "$(w "$ROOT/tools/snapshot/Snapshot.as")" > /dev/null
cat > "$OUT/Snapshot-app.xml" <<X
<?xml version="1.0" encoding="utf-8"?>
<application xmlns="http://ns.adobe.com/air/application/51.4">
  <id>dev.thirdaxis.snapshot</id><filename>Snapshot</filename><versionNumber>1.0</versionNumber>
  <initialWindow><content>Snapshot.swf</content><visible>false</visible></initialWindow>
</application>
X
"$SDK/bin/adl.exe" "$(w "$OUT/Snapshot-app.xml")" "$(w "$OUT")" -- "$(w "$ROOT/data/level2.json")" "$(w "$OUT")"
cat "$OUT/log.txt"
