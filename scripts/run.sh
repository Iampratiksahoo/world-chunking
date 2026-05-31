#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd -- "${SCRIPT_DIR}/.." && pwd)"

BUILD_DIR="${BUILD_DIR:-build}"
BUILD_TYPE="${BUILD_TYPE:-Debug}"
APP_NAME="${APP_NAME:-WorldChunkingBootstrap}"

cd "$PROJECT_ROOT"

candidates=(
    "${BUILD_DIR}/${APP_NAME}.exe"
    "${BUILD_DIR}/${BUILD_TYPE}/${APP_NAME}.exe"
    "${BUILD_DIR}/bin/${APP_NAME}.exe"
    "${BUILD_DIR}/bin/${BUILD_TYPE}/${APP_NAME}.exe"
)

for exe in "${candidates[@]}"; do
    if [[ -f "$exe" ]]; then
        echo "Running ${exe}"
        "./${exe}"
        exit 0
    fi
done

echo "Could not find ${APP_NAME}.exe in ${BUILD_DIR}." >&2
echo "Build first with: TOOLCHAIN=mingw ./scripts/clean_build.sh" >&2
exit 1

