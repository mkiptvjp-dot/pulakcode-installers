#!/usr/bin/env bash
# Builds dist/PulakCode-Mac.pkg. Must run on macOS (needs pkgbuild/productbuild).
set -euo pipefail
cd "$(dirname "$0")"

VERSION="${VERSION:-1.0.0}"
IDENTIFIER="com.pulakai.pulakcode"

if [[ "$(uname -s)" != "Darwin" ]]; then
  echo "build-mac.sh must be run on macOS (pkgbuild/productbuild are macOS-only)." >&2
  exit 1
fi
for tool in pkgbuild productbuild; do
  command -v "$tool" >/dev/null 2>&1 || { echo "Missing required tool: $tool" >&2; exit 1; }
done

chmod +x macos/scripts/postinstall
rm -rf build dist
mkdir -p build dist

# No payload: the postinstall script does all the work (downloads + config).
pkgbuild \
  --nopayload \
  --scripts macos/scripts \
  --identifier "$IDENTIFIER" \
  --version "$VERSION" \
  build/PulakCode-Component.pkg

productbuild \
  --package build/PulakCode-Component.pkg \
  dist/PulakCode-Mac.pkg

echo "Built: $(pwd)/dist/PulakCode-Mac.pkg"
