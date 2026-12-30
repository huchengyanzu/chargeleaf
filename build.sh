#!/bin/zsh
set -eu
cd "${0:A:h}"
mkdir -p dist
STAGING=$(/usr/bin/mktemp -d "${TMPDIR:-/tmp}/ChargeLeafBuild.XXXXXXXX")
trap 'rm -rf -- "$STAGING"' EXIT
APP="$STAGING/小满充电.app"
A="$APP/Contents"
H="$A/Helpers/ChargeLeafControl"
mkdir -p build "$A/MacOS" "$A/Resources" "$A/Helpers"
C=(xcrun clang -arch arm64 -mmacosx-version-min=15.0 -std=gnu17 -Os -Wall -Wextra -Werror)
$C -DLEAF_HELPER Sources/*.c -framework IOKit -framework CoreFoundation -o "$H"
codesign --force --sign - --options runtime --identifier local.chargeleaf.control "$H"
for f in Control Hardware Link; do
  $C -c Sources/$f.c -o "build/$f.o"
done
python3 - "$H" <<'PY'
import json,hashlib,pathlib,sys
P=pathlib.Path
with open("build/Embedded.swift","w") as out:
 for k,v in {"authorizationSource":P("Sources/Authorize.applescript").read_text(),"launchScript":P("Sources/launch.sh").read_text(),"helperDigest":hashlib.sha256(P(sys.argv[1]).read_bytes()).hexdigest()}.items():
  print("let "+k+" = "+json.dumps(v,ensure_ascii=False),file=out)
PY
S=(xcrun swiftc -swift-version 5 -target arm64-apple-macos15.0 -import-objc-header Sources/Leaf.h Sources/*.swift build/Embedded.swift build/{Control,Hardware,Link}.o -framework IOKit -framework CoreFoundation)
if [[ "${1:-}" == preview ]]; then
  $S -D PREVIEW Tests/Preview.swift -o build/preview
  build/preview
  exit 0
fi
$S -O -whole-module-optimization -o "$A/MacOS/ChargeLeaf"
cp Assets/Info.plist "$A/Info.plist"
cp Assets/使用说明.txt "$A/Resources/"
xcrun swift Assets/Icon.swift
iconutil -c icns build/ChargeLeaf.iconset -o "$A/Resources/ChargeLeaf.icns"
codesign --force --sign - --options runtime "$APP"
codesign --verify --strict --deep --verbose=2 "$APP"
python3 - "$APP" <<'ZIP'
from pathlib import Path
import sys,zipfile
app=Path(sys.argv[1])
with zipfile.ZipFile("dist/小满充电.zip","w",compression=zipfile.ZIP_DEFLATED) as archive:
 for f in sorted(app.rglob("*")):
  if f.is_file():
   archive.write(f, f.relative_to(app.parent))
ZIP
ditto -x -k "$PWD/dist/小满充电.zip" "$STAGING/verified"
codesign --verify --strict --deep --verbose=2 "$STAGING/verified/小满充电.app"
cmp "$H" "$STAGING/verified/小满充电.app/Contents/Helpers/ChargeLeafControl"
