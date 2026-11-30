#!/usr/bin/env bash
# One-time (and after pulling dependency changes) setup for macOS/Linux.
set -euo pipefail
cd "$(dirname "$0")/.."

rokit install
wally install
rojo sourcemap default.project.json --output sourcemap.json
wally-package-types --sourcemap sourcemap.json Packages/

echo "Done. Now run: rojo serve"
