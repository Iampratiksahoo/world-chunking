#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd -- "${SCRIPT_DIR}/.." && pwd)"

"${SCRIPT_DIR}/clean_project.sh"

cd "$PROJECT_ROOT"

BUILD_DIR="${BUILD_DIR:-build}"
BUILD_TYPE="${BUILD_TYPE:-Debug}"
CMAKE_ARCH="${CMAKE_ARCH:-x64}"
CMAKE_GENERATOR="${CMAKE_GENERATOR:-}"
TOOLCHAIN="${TOOLCHAIN:-auto}"

cmake_args=(-S "$PROJECT_ROOT" -B "$BUILD_DIR")
build_args=(--build "$BUILD_DIR")

add_mingw_to_path_if_present() {
    if [[ -n "${MINGW_BIN:-}" && -d "$MINGW_BIN" ]]; then
        export PATH="${MINGW_BIN}:${PATH}"
    fi

    if command -v mingw32-make >/dev/null 2>&1 && command -v g++ >/dev/null 2>&1; then
        return 0
    fi

    local candidate
    for candidate in /c/msys64/ucrt64/bin /c/msys64/mingw64/bin /c/msys64/clang64/bin; do
        if [[ -d "$candidate" ]]; then
            export PATH="${candidate}:${PATH}"
            if command -v mingw32-make >/dev/null 2>&1 && command -v g++ >/dev/null 2>&1; then
                return 0
            fi
        fi
    done

    return 1
}

require_mingw_tools() {
    if ! add_mingw_to_path_if_present; then
        echo "MinGW tools were not found." >&2
        echo "Install MSYS2 MinGW/UCRT64, then run from Git Bash with one of:" >&2
        echo "  TOOLCHAIN=mingw ./scripts/clean_build.sh" >&2
        echo "  MINGW_BIN=/c/msys64/ucrt64/bin TOOLCHAIN=mingw ./scripts/clean_build.sh" >&2
        exit 1
    fi
}

if [[ -n "$CMAKE_GENERATOR" ]]; then
    cmake_args+=(-G "$CMAKE_GENERATOR")
else
    case "$TOOLCHAIN" in
        mingw)
            require_mingw_tools
            CMAKE_GENERATOR="MinGW Makefiles"
            cmake_args+=(-G "$CMAKE_GENERATOR")
            ;;
        vs|visualstudio)
            if cmake --help | grep -q "Visual Studio 18 2026"; then
                CMAKE_GENERATOR="Visual Studio 18 2026"
            elif cmake --help | grep -q "Visual Studio 17 2022"; then
                CMAKE_GENERATOR="Visual Studio 17 2022"
            else
                echo "No supported Visual Studio generator found in cmake --help." >&2
                exit 1
            fi
            cmake_args+=(-G "$CMAKE_GENERATOR")
            ;;
        auto)
            if add_mingw_to_path_if_present; then
                CMAKE_GENERATOR="MinGW Makefiles"
                cmake_args+=(-G "$CMAKE_GENERATOR")
            elif cmake --help | grep -q "Visual Studio 18 2026"; then
                CMAKE_GENERATOR="Visual Studio 18 2026"
                cmake_args+=(-G "$CMAKE_GENERATOR")
            elif cmake --help | grep -q "Visual Studio 17 2022"; then
                CMAKE_GENERATOR="Visual Studio 17 2022"
                cmake_args+=(-G "$CMAKE_GENERATOR")
            fi
            ;;
        *)
            echo "Unknown TOOLCHAIN '${TOOLCHAIN}'. Use auto, mingw, or vs." >&2
            exit 1
            ;;
    esac
fi

if [[ "$CMAKE_GENERATOR" == "MinGW Makefiles" ]]; then
    require_mingw_tools
fi

if [[ "$CMAKE_GENERATOR" == Visual\ Studio* ]]; then
    cmake_args+=(-A "$CMAKE_ARCH")
    build_args+=(--config "$BUILD_TYPE")
elif [[ -n "$BUILD_TYPE" ]]; then
    cmake_args+=(-DCMAKE_BUILD_TYPE="$BUILD_TYPE")
fi

echo "Configuring: cmake ${cmake_args[*]}"
cmake "${cmake_args[@]}"

echo "Building: cmake ${build_args[*]}"
cmake "${build_args[@]}"
