#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd -- "${SCRIPT_DIR}/.." && pwd)"

cd "$PROJECT_ROOT"

remove_path() {
    local target="$1"

    if [[ ! -e "$target" ]]; then
        return 0
    fi

    local parent
    parent="$(cd -- "$(dirname -- "$target")" && pwd -P)"
    local resolved="${parent}/$(basename -- "$target")"

    case "$resolved" in
        "$PROJECT_ROOT"/*)
            rm -rf -- "$target"
            echo "Removed ${target}"
            ;;
        *)
            echo "Refusing to remove path outside project: ${resolved}" >&2
            exit 1
            ;;
    esac
}

shopt -s nullglob

for path in build build-* cmake-build-* out bin; do
    remove_path "$path"
done

remove_path "CMakeCache.txt"
remove_path "CMakeFiles"
remove_path "external/generated"
remove_path "external/lib"

mkdir -p external/lib

echo "Project build artifacts cleaned."
