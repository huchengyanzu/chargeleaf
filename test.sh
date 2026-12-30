#!/bin/zsh
set -eu
cd "${0:A:h}"
mkdir -p build
C=(xcrun clang -arch arm64 -mmacosx-version-min=15.0 -ISources -std=gnu17 -O2 -Wall -Wextra -Werror)
$C -DLEAF_HELPER Tests/Policy.c Sources/Control.c -o build/policy
build/policy
$C -DLEAF_TEST -DLEAF_HELPER Tests/Stub.c Sources/{Control,Link,Helper}.c -o build/stub
$C -DLEAF_TEST Tests/LinkTest.c Sources/Link.c -o build/testlink
export HASH=$(/usr/bin/shasum -a 256 build/stub | cut -d ' ' -f 1)
build/testlink
osacompile -o build/Authorize.scpt Sources/Authorize.applescript
# Check osascript argument handling, hashing, and background handoff with a
# non-privileged stub. The test never invokes the authorization dialog.
python3 Tests/LaunchTest.py
$C -c Sources/Hardware.c -o build/MeterHardware.o
$C -c Sources/Control.c -o build/MeterControl.o
xcrun swiftc -swift-version 5 -target arm64-apple-macos15.0 -import-objc-header Sources/Leaf.h \
  Sources/Meter.swift Tests/MeterTests.swift build/Meter{Hardware,Control}.o \
  -framework IOKit -framework CoreFoundation -o build/meter-tests
build/meter-tests
