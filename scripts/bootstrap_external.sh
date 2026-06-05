#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
EXTERNAL_DIR="${ROOT_DIR}/external"
INCLUDE_DIR="${EXTERNAL_DIR}/include"

GLFW_VERSION="3.4"
GLM_VERSION="1.0.1"
IMGUI_VERSION="1.91.9b"

CXX="${CXX:-clang++}"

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

download() {
    local url="$1"
    local output="$2"

    if [[ -f "$output" ]]; then
        return 0
    fi

    echo "Downloading ${url}"
    curl -L "$url" -o "$output"
}

compile_archive() {
    local lib="$1"
    shift
    local objects=("$@")

    mkdir -p "$(dirname "$lib")"
    ar rcs "$lib" "${objects[@]}"
}

copy_headers() {
    rm -rf "${INCLUDE_DIR}/GLFW" "${INCLUDE_DIR}/glm" "${INCLUDE_DIR}/backends"
    mkdir -p "${INCLUDE_DIR}" "${INCLUDE_DIR}/backends"

    cp -R "${GLFW_SRC}/include/GLFW" "${INCLUDE_DIR}/"
    cp -R "${GLM_SRC}/glm" "${INCLUDE_DIR}/"

    cp "${IMGUI_SRC}/imconfig.h" "${INCLUDE_DIR}/"
    cp "${IMGUI_SRC}/imgui.h" "${INCLUDE_DIR}/"
    cp "${IMGUI_SRC}/imgui_internal.h" "${INCLUDE_DIR}/"
    cp "${IMGUI_SRC}"/imstb_*.h "${INCLUDE_DIR}/"

    cp "${IMGUI_SRC}/backends/imgui_impl_glfw.h" "${INCLUDE_DIR}/"
    cp "${IMGUI_SRC}/backends/imgui_impl_opengl3.h" "${INCLUDE_DIR}/"
    cp "${IMGUI_SRC}/backends/imgui_impl_opengl3_loader.h" "${INCLUDE_DIR}/"
    cp "${IMGUI_SRC}/backends/imgui_impl_glfw.h" "${INCLUDE_DIR}/backends/"
    cp "${IMGUI_SRC}/backends/imgui_impl_opengl3.h" "${INCLUDE_DIR}/backends/"
    cp "${IMGUI_SRC}/backends/imgui_impl_opengl3_loader.h" "${INCLUDE_DIR}/backends/"

    rm -f "${INCLUDE_DIR}/glm/CMakeLists.txt"
}

build_glfw() {
    local out_dir="${BUILD_WORK_DIR}/glfw"
    local lib="${LIB_DIR}/libglfw3.a"
    local cflags=(
        -I"${GLFW_SRC}/include"
        -I"${GLFW_SRC}/src"
    )
    local c_sources=(
        context.c
        init.c
        input.c
        monitor.c
        platform.c
        vulkan.c
        window.c
        egl_context.c
        osmesa_context.c
        null_init.c
        null_monitor.c
        null_window.c
        null_joystick.c
    )
    local objc_sources=()
    local objects=()

    case "$TARGET_OS" in
        darwin)
            cflags+=(-D_GLFW_COCOA -DGL_SILENCE_DEPRECATION)
            c_sources+=(
                cocoa_time.c
                posix_module.c
                posix_thread.c
            )
            objc_sources+=(
                cocoa_init.m
                cocoa_joystick.m
                cocoa_monitor.m
                cocoa_window.m
                nsgl_context.m
            )
            ;;
        linux)
            cflags+=(-D_GLFW_X11)
            c_sources+=(
                posix_time.c
                posix_module.c
                posix_thread.c
                posix_poll.c
                linux_joystick.c
                x11_init.c
                x11_monitor.c
                x11_window.c
                xkb_unicode.c
                glx_context.c
            )
            ;;
        windows)
            cflags+=(-D_GLFW_WIN32)
            c_sources+=(
                win32_init.c
                win32_joystick.c
                win32_module.c
                win32_monitor.c
                win32_thread.c
                win32_time.c
                win32_window.c
                wgl_context.c
            )
            ;;
        *)
            echo "Unsupported target: ${TARGET}" >&2
            exit 1
            ;;
    esac

    rm -rf "$out_dir"
    mkdir -p "$out_dir"

    for src in "${c_sources[@]}"; do
        local obj="${out_dir}/${src%.c}.o"
        "$CXX" -x c -std=c99 "${cflags[@]}" -c "${GLFW_SRC}/src/${src}" -o "$obj"
        objects+=("$obj")
    done

    for src in "${objc_sources[@]}"; do
        local obj="${out_dir}/${src%.m}.o"
        "$CXX" -x objective-c "${cflags[@]}" -c "${GLFW_SRC}/src/${src}" -o "$obj"
        objects+=("$obj")
    done

    compile_archive "$lib" "${objects[@]}"
}

build_imgui() {
    local out_dir="${BUILD_WORK_DIR}/imgui"
    local lib="${LIB_DIR}/libimgui.a"
    local cxxflags=(
        -std=c++20
        -I"${INCLUDE_DIR}"
        -I"${IMGUI_SRC}"
        -I"${IMGUI_SRC}/backends"
    )
    local sources=(
        "${IMGUI_SRC}/imgui.cpp"
        "${IMGUI_SRC}/imgui_draw.cpp"
        "${IMGUI_SRC}/imgui_tables.cpp"
        "${IMGUI_SRC}/imgui_widgets.cpp"
        "${IMGUI_SRC}/backends/imgui_impl_glfw.cpp"
        "${IMGUI_SRC}/backends/imgui_impl_opengl3.cpp"
    )
    local objects=()

    rm -rf "$out_dir"
    mkdir -p "$out_dir"

    for src in "${sources[@]}"; do
        local base
        base="$(basename "$src")"
        local obj="${out_dir}/${base%.cpp}.o"
        "$CXX" "${cxxflags[@]}" -c "$src" -o "$obj"
        objects+=("$obj")
    done

    compile_archive "$lib" "${objects[@]}"
}

TARGET="${TARGET:-$(detect_target)}"
TARGET_OS="${TARGET%%-*}"
LIB_DIR="${EXTERNAL_DIR}/lib/${TARGET}"
CACHE_DIR="${CACHE_DIR:-${TMPDIR:-/tmp}/world-chunking-deps}"
ARCHIVE_DIR="${CACHE_DIR}/archives"
WORK_DIR="${CACHE_DIR}/work/${TARGET}"
BUILD_WORK_DIR="${CACHE_DIR}/build/${TARGET}"

mkdir -p "$ARCHIVE_DIR" "$WORK_DIR" "$BUILD_WORK_DIR" "$LIB_DIR"

download "https://github.com/glfw/glfw/archive/refs/tags/${GLFW_VERSION}.zip" "${ARCHIVE_DIR}/glfw-${GLFW_VERSION}.zip"
download "https://github.com/g-truc/glm/archive/refs/tags/${GLM_VERSION}.zip" "${ARCHIVE_DIR}/glm-${GLM_VERSION}.zip"
download "https://github.com/ocornut/imgui/archive/refs/tags/v${IMGUI_VERSION}.zip" "${ARCHIVE_DIR}/imgui-${IMGUI_VERSION}.zip"

rm -rf "$WORK_DIR"
mkdir -p "$WORK_DIR"

unzip -q "${ARCHIVE_DIR}/glfw-${GLFW_VERSION}.zip" -d "$WORK_DIR"
unzip -q "${ARCHIVE_DIR}/glm-${GLM_VERSION}.zip" -d "$WORK_DIR"
unzip -q "${ARCHIVE_DIR}/imgui-${IMGUI_VERSION}.zip" -d "$WORK_DIR"

GLFW_SRC="${WORK_DIR}/glfw-${GLFW_VERSION}"
GLM_SRC="${WORK_DIR}/glm-${GLM_VERSION}"
IMGUI_SRC="${WORK_DIR}/imgui-${IMGUI_VERSION}"

copy_headers
build_glfw
build_imgui

echo "Bootstrapped ${TARGET} dependencies in ${LIB_DIR}"
