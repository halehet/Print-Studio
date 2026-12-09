#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"

# The standalone CLT Swift Build engine locates Testing.framework but currently
# omits its macro plugin. Explicitly load the bundled plugin when using CLT.
PRINT_STUDIO_TEST_ARGS=(--disable-xctest)
PRINT_STUDIO_DEVELOPER_DIR="$(xcode-select -p)"
PRINT_STUDIO_TEST_PLUGIN="$PRINT_STUDIO_DEVELOPER_DIR/usr/lib/swift/host/plugins/testing/libTestingMacros.dylib"
if [[ "$PRINT_STUDIO_DEVELOPER_DIR" == */CommandLineTools ]] && [ -f "$PRINT_STUDIO_TEST_PLUGIN" ]; then
    PRINT_STUDIO_TEST_ARGS+=(-Xswiftc -load-plugin-library -Xswiftc "$PRINT_STUDIO_TEST_PLUGIN")
fi
swift test "${PRINT_STUDIO_TEST_ARGS[@]}" "$@"
