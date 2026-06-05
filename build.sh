#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
EXTERNAL_DIR="${ROOT_DIR}/external"
INCLUDE_DIR="${EXTERNAL_DIR}/include"
BUILD_DIR="${ROOT_DIR}/build"

CXX="${CXX:-clang++}"
APP_NAME="${APP_NAME:-world-chunking}"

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
    APP_BIN="${BUILD_DIR}/${TARGET}/${APP_NAME}.exe"
else
    APP_BIN="${BUILD_DIR}/${TARGET}/${APP_NAME}"
fi

require_file() {
    local path="$1"

    if [[ ! -f "$path" ]]; then
        echo "Missing required file: ${path}" >&2
        echo "Run ./scripts/bootstrap_external.sh on that target platform to create it." >&2
        exit 1
    fi
}

require_file "${INCLUDE_DIR}/GLFW/glfw3.h"
require_file "${INCLUDE_DIR}/glm/glm.hpp"
require_file "${INCLUDE_DIR}/imgui.h"
require_file "${INCLUDE_DIR}/imgui_impl_glfw.h"
require_file "${INCLUDE_DIR}/imgui_impl_opengl3.h"
require_file "${LIB_DIR}/libglfw3.a"
require_file "${LIB_DIR}/libimgui.a"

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
