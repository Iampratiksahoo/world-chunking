#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
EXTERNAL_DIR="${ROOT_DIR}/external"
INCLUDE_DIR="${EXTERNAL_DIR}/include"
BUILD_DIR="${ROOT_DIR}/build"

APP_NAME="${APP_NAME:-world-chunking}"

find_tool() {
    local tool

    for tool in "$@"; do
        if command -v "$tool" >/dev/null 2>&1; then
            command -v "$tool"
            return 0
        fi
    done

    return 1
}

add_common_windows_tool_paths() {
    local candidate

    for candidate in \
        "/c/Program Files/LLVM/bin" \
        "/c/Program Files/Microsoft Visual Studio/18/Community/VC/Tools/Llvm/bin" \
        "/c/Program Files/Microsoft Visual Studio/18/Community/VC/Tools/Llvm/x64/bin" \
        /c/msys64/clang64/bin \
        /c/msys64/mingw64/bin \
        /c/msys64/ucrt64/bin; do
        if [[ -d "$candidate" ]]; then
            export PATH="${candidate}:${PATH}"
        fi
    done
}

select_cxx() {
    if [[ -n "${CXX:-}" ]]; then
        echo "$CXX"
        return 0
    fi

    if [[ "$TARGET_OS" == "windows" ]]; then
        find_tool g++ clang++ c++ || true
    else
        find_tool clang++ g++ c++ || true
    fi
}

require_cxx() {
    if [[ -z "$CXX" ]]; then
        echo "Missing required tool: C++ compiler (g++, clang++, or c++)" >&2
        exit 1
    fi
}

detect_target() {
    local os
    local arch

    os="$(uname -s)"
    arch="$(uname -m)"

    case "$os" in
        Darwin) os="darwin" ;;
        Linux) os="linux" ;;
        MINGW*|MSYS*|CYGWIN*) os="windows" ;;
        *)
            echo "Unsupported host OS: ${os}" >&2
            exit 1
            ;;
    esac

    case "$arch" in
        arm64|aarch64) arch="arm64" ;;
        x86_64|amd64) arch="x86_64" ;;
        *)
            echo "Unsupported host architecture: ${arch}" >&2
            exit 1
            ;;
    esac

    echo "${os}-${arch}"
}

TARGET="${TARGET:-$(detect_target)}"
TARGET_OS="${TARGET%%-*}"
LIB_DIR="${EXTERNAL_DIR}/lib/${TARGET}"

if [[ "$TARGET_OS" == "windows" ]]; then
    add_common_windows_tool_paths
fi

CXX="$(select_cxx)"
require_cxx

if [[ "$TARGET_OS" == "windows" ]]; then
    APP_BIN="${BUILD_DIR}/${TARGET}/${APP_NAME}.exe"
else
    APP_BIN="${BUILD_DIR}/${TARGET}/${APP_NAME}"
fi

has_file() {
    local path="$1"
    [[ -f "$path" ]]
}

require_file() {
    local path="$1"

    has_file "$path" || {
        echo "Missing required file after bootstrap: ${path}" >&2
        exit 1
    }
}

ensure_dependencies() {
    local missing=0
    local required_files=(
        "${INCLUDE_DIR}/GLFW/glfw3.h"
        "${INCLUDE_DIR}/glm/glm.hpp"
        "${INCLUDE_DIR}/imgui.h"
        "${INCLUDE_DIR}/imgui_impl_glfw.h"
        "${INCLUDE_DIR}/imgui_impl_opengl3.h"
        "${LIB_DIR}/libglfw3.a"
        "${LIB_DIR}/libimgui.a"
    )

    for path in "${required_files[@]}"; do
        if ! has_file "$path"; then
            missing=1
            break
        fi
    done

    if [[ "$missing" -eq 1 ]]; then
        echo "External dependencies are missing for ${TARGET}; bootstrapping..."
        TARGET="$TARGET" CXX="$CXX" "${ROOT_DIR}/scripts/bootstrap_external.sh"
    fi

    for path in "${required_files[@]}"; do
        require_file "$path"
    done
}

ensure_dependencies

compile_args=(
    -std=c++20
    -Wall
    -Wextra
    -Wpedantic
    -I"${INCLUDE_DIR}"
    "${ROOT_DIR}/source/main.cpp"
    "${LIB_DIR}/libimgui.a"
    "${LIB_DIR}/libglfw3.a"
)

case "$TARGET_OS" in
    darwin)
        link_args=(
            -framework Cocoa
            -framework IOKit
            -framework CoreFoundation
            -framework OpenGL
        )
        ;;
    linux)
        link_args=(
            -lGL
            -ldl
            -lpthread
            -lm
            -lX11
            -lXrandr
            -lXi
            -lXcursor
            -lXinerama
        )
        ;;
    windows)
        compile_args+=(-D_CRT_SECURE_NO_WARNINGS -Wno-language-extension-token)
        link_args=(
            -lopengl32
            -lgdi32
            -luser32
            -lshell32
            -limm32
            -lole32
            -luuid
            -lwinmm
        )
        ;;
    *)
        echo "Unsupported target: ${TARGET}" >&2
        exit 1
        ;;
esac

mkdir -p "$(dirname "$APP_BIN")"

"$CXX" "${compile_args[@]}" "${link_args[@]}" -o "$APP_BIN"

echo "Built ${APP_BIN}"
