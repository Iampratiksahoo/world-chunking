cmake_minimum_required(VERSION 3.24)

project(WorldChunkingBootstrap
    VERSION 0.1.0
    LANGUAGES C CXX
)

# Visual Studio generator example:
#   cmake -S . -B build -A x64
#   cmake --build build --config Debug
#
# Ninja/NMake example from an x64 developer shell:
#   cmake -S . -B build
#   cmake --build build

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_CXX_EXTENSIONS OFF)

if(NOT CMAKE_SIZEOF_VOID_P EQUAL 8)
    message(FATAL_ERROR "This bootstrap is intended for x64 builds. With Visual Studio, configure with: cmake -S . -B build -A x64")
endif()

list(APPEND CMAKE_MODULE_PATH "${CMAKE_CURRENT_SOURCE_DIR}/cmake")

include(BootstrapDependencies)

add_executable(${PROJECT_NAME}
    source/main.cpp
)

target_link_libraries(${PROJECT_NAME}
    PRIVATE
        OpenGL::GL
        glfw
        glad
        glm::glm
        imgui
)

target_include_directories(${PROJECT_NAME}
    PRIVATE
        "${BOOTSTRAP_EXTERNAL_INCLUDE_DIR}"
)

if(MSVC)
    target_compile_options(${PROJECT_NAME} PRIVATE /W4 /permissive-)
else()
    target_compile_options(${PROJECT_NAME} PRIVATE -Wall -Wextra -Wpedantic)
endif()
