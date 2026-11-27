#!/usr/bin/env bash
# Compile-check the ActionScript sources with the Animate 2024 compiler (no FLA needed).
# Catches syntax and strict-mode type errors. Does NOT run the game or check FLA-side assets.
# Usage: bash tools/check.sh
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
ANIMATE="/c/Program Files/Adobe/Adobe Animate 2024"
AS3="$ANIMATE/Common/Configuration/ActionScript 3.0"
JAVA="$ANIMATE/jre/bin/java.exe"
OUT="${TMPDIR:-${TEMP:-/tmp}}/octahero-check"

rm -rf "$OUT"; mkdir -p "$OUT/src"
cp "$ROOT"/*.as "$OUT/src/"
[ -d "$ROOT/src" ] && cp -r "$ROOT/src/." "$OUT/src/" || true
cp "$ROOT/tools/stubs/"*.as "$OUT/src/"

# Inject auto-declared stage instances right after "class Main ... {"
python - "$OUT/src/Main.as" "$ROOT/tools/stubs/StageInstances.txt" <<'PY'
import sys, re
main, inst = sys.argv[1], sys.argv[2]
src = open(main, encoding='utf-8-sig').read()
lines = open(inst, encoding='utf-8').read().splitlines()
imports = '\n'.join(l for l in lines if l.startswith('import '))
decl = '\n'.join(l for l in lines if l.startswith('public var'))
src, n = re.subn(r'(class\s+Main\b[^{]*\{)', lambda m: m.group(1) + '\n' + decl + '\n', src, count=1)
assert n == 1, 'class Main not found'
src, n = re.subn(r'(package\s*\{)', lambda m: m.group(1) + '\n' + imports + '\n', src, count=1)
assert n == 1, 'package block not found'
open(main, 'w', encoding='utf-8').write(src)
PY

# Compile the FLA's frame scripts inside their classes, like Animate does
python "$ROOT/tools/inject_frame_scripts.py" "$ROOT/OctaHero.fla" "$OUT/src"

w() { cygpath -w "$1"; }
"$JAVA" -Xmx512m -jar "$(w "$AS3/bin/mxmlc.jar")" \
  +flexlib="$(w "$AS3/flex_sdk/4.5.0/frameworks")" -theme= -compiler.fonts.local-fonts-snapshot= -compiler.fonts.managers=flash.fonts.JREFontManager \
  -load-config= \
  -external-library-path+="$(w "$AS3/FP32.0/playerglobal.swc")" \
  -source-path+="$(w "$OUT/src")" \
  -strict=true -warnings=true -show-actionscript-warnings=true \
  -output="$(w "$OUT/check.swf")" \
  "$(w "$OUT/src/Main.as")"
echo "CHECK OK"
