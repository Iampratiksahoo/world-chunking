set(BOOTSTRAP_EXTERNAL_DIR "${CMAKE_SOURCE_DIR}/external" CACHE PATH "Directory for downloaded third-party headers and libraries")
set(BOOTSTRAP_EXTERNAL_INCLUDE_DIR "${BOOTSTRAP_EXTERNAL_DIR}/include" CACHE PATH "Mirrored third-party include directory")
set(BOOTSTRAP_EXTERNAL_LIB_DIR "${BOOTSTRAP_EXTERNAL_DIR}/lib" CACHE PATH "Third-party library output directory")
set(FETCHCONTENT_BASE_DIR "${BOOTSTRAP_EXTERNAL_DIR}/src" CACHE PATH "Downloaded third-party source directory" FORCE)

include(FetchContent)

file(MAKE_DIRECTORY
    "${BOOTSTRAP_EXTERNAL_INCLUDE_DIR}"
    "${BOOTSTRAP_EXTERNAL_LIB_DIR}"
)

set(CMAKE_ARCHIVE_OUTPUT_DIRECTORY "${BOOTSTRAP_EXTERNAL_LIB_DIR}")
set(CMAKE_LIBRARY_OUTPUT_DIRECTORY "${BOOTSTRAP_EXTERNAL_LIB_DIR}")

foreach(config DEBUG RELEASE RELWITHDEBINFO MINSIZEREL)
    set(CMAKE_ARCHIVE_OUTPUT_DIRECTORY_${config} "${BOOTSTRAP_EXTERNAL_LIB_DIR}")
    set(CMAKE_LIBRARY_OUTPUT_DIRECTORY_${config} "${BOOTSTRAP_EXTERNAL_LIB_DIR}")
endforeach()

function(bootstrap_place_library_artifacts target_name)
    if(TARGET "${target_name}")
        set_target_properties("${target_name}" PROPERTIES
            ARCHIVE_OUTPUT_DIRECTORY "${BOOTSTRAP_EXTERNAL_LIB_DIR}"
            LIBRARY_OUTPUT_DIRECTORY "${BOOTSTRAP_EXTERNAL_LIB_DIR}"
        )

        foreach(config DEBUG RELEASE RELWITHDEBINFO MINSIZEREL)
            set_target_properties("${target_name}" PROPERTIES
                ARCHIVE_OUTPUT_DIRECTORY_${config} "${BOOTSTRAP_EXTERNAL_LIB_DIR}"
                LIBRARY_OUTPUT_DIRECTORY_${config} "${BOOTSTRAP_EXTERNAL_LIB_DIR}"
            )
        endforeach()
    endif()
endfunction()

set(FETCHCONTENT_QUIET OFF)

find_package(OpenGL REQUIRED)

set(GLFW_BUILD_DOCS OFF CACHE BOOL "" FORCE)
set(GLFW_BUILD_EXAMPLES OFF CACHE BOOL "" FORCE)
set(GLFW_BUILD_TESTS OFF CACHE BOOL "" FORCE)
set(GLFW_INSTALL OFF CACHE BOOL "" FORCE)

FetchContent_Declare(
    glfw
    URL https://github.com/glfw/glfw/archive/refs/tags/3.4.zip
    DOWNLOAD_EXTRACT_TIMESTAMP TRUE
)

FetchContent_Declare(
    glm
    URL https://github.com/g-truc/glm/archive/refs/tags/1.0.1.zip
    DOWNLOAD_EXTRACT_TIMESTAMP TRUE
)

FetchContent_Declare(
    glad
    URL https://github.com/Dav1dde/glad/archive/refs/tags/v2.0.8.zip
    DOWNLOAD_EXTRACT_TIMESTAMP TRUE
)

FetchContent_Declare(
    imgui_source
    URL https://github.com/ocornut/imgui/archive/refs/tags/v1.91.9b.zip
    DOWNLOAD_EXTRACT_TIMESTAMP TRUE
)

FetchContent_MakeAvailable(glfw glm imgui_source)

FetchContent_GetProperties(glad)
if(NOT glad_POPULATED)
    cmake_policy(PUSH)
    if(POLICY CMP0169)
        cmake_policy(SET CMP0169 OLD)
    endif()
    FetchContent_Populate(glad)
    cmake_policy(POP)
endif()

find_package(Python3 REQUIRED COMPONENTS Interpreter)

set(BOOTSTRAP_EXTERNAL_PYTHON_DIR "${BOOTSTRAP_EXTERNAL_DIR}/python")
set(BOOTSTRAP_GLAD_GENERATED_DIR "${BOOTSTRAP_EXTERNAL_DIR}/generated/glad")
set(BOOTSTRAP_GLAD_REQUIREMENTS_STAMP "${BOOTSTRAP_EXTERNAL_PYTHON_DIR}/.glad_requirements_installed")

if(NOT EXISTS "${BOOTSTRAP_GLAD_REQUIREMENTS_STAMP}")
    file(MAKE_DIRECTORY "${BOOTSTRAP_EXTERNAL_PYTHON_DIR}")

    execute_process(
        COMMAND "${Python3_EXECUTABLE}" -m pip install --upgrade --target "${BOOTSTRAP_EXTERNAL_PYTHON_DIR}" -r "${glad_SOURCE_DIR}/requirements.txt"
        RESULT_VARIABLE BOOTSTRAP_GLAD_PIP_RESULT
    )

    if(NOT BOOTSTRAP_GLAD_PIP_RESULT EQUAL 0)
        message(FATAL_ERROR "Failed to install GLAD generator requirements into ${BOOTSTRAP_EXTERNAL_PYTHON_DIR}")
    endif()

    file(WRITE "${BOOTSTRAP_GLAD_REQUIREMENTS_STAMP}" "installed\n")
endif()

set(BOOTSTRAP_GLAD_HEADER "${BOOTSTRAP_GLAD_GENERATED_DIR}/include/glad/gl.h")
set(BOOTSTRAP_GLAD_KHR_HEADER "${BOOTSTRAP_GLAD_GENERATED_DIR}/include/KHR/khrplatform.h")
set(BOOTSTRAP_GLAD_SOURCE "${BOOTSTRAP_GLAD_GENERATED_DIR}/src/gl.c")

add_custom_command(
    OUTPUT
        "${BOOTSTRAP_GLAD_HEADER}"
        "${BOOTSTRAP_GLAD_KHR_HEADER}"
        "${BOOTSTRAP_GLAD_SOURCE}"
    COMMAND "${CMAKE_COMMAND}" -E env "PYTHONPATH=${BOOTSTRAP_EXTERNAL_PYTHON_DIR}"
        "${Python3_EXECUTABLE}" -m glad
        --out-path "${BOOTSTRAP_GLAD_GENERATED_DIR}"
        --api gl:core=3.3
        --reproducible
        c
    WORKING_DIRECTORY "${glad_SOURCE_DIR}"
    COMMENT "Generating GLAD OpenGL 3.3 core loader"
)

add_library(glad STATIC
    "${BOOTSTRAP_GLAD_SOURCE}"
)

target_include_directories(glad
    PUBLIC
        "${BOOTSTRAP_GLAD_GENERATED_DIR}/include"
)

add_library(imgui STATIC
    "${imgui_source_SOURCE_DIR}/imgui.cpp"
    "${imgui_source_SOURCE_DIR}/imgui_draw.cpp"
    "${imgui_source_SOURCE_DIR}/imgui_tables.cpp"
    "${imgui_source_SOURCE_DIR}/imgui_widgets.cpp"
    "${imgui_source_SOURCE_DIR}/backends/imgui_impl_glfw.cpp"
    "${imgui_source_SOURCE_DIR}/backends/imgui_impl_opengl3.cpp"
)

target_include_directories(imgui
    PUBLIC
        "${imgui_source_SOURCE_DIR}"
        "${imgui_source_SOURCE_DIR}/backends"
)

target_link_libraries(imgui
    PUBLIC
        glfw
        glad
        OpenGL::GL
)

target_compile_definitions(imgui PUBLIC IMGUI_IMPL_OPENGL_LOADER_GLAD2)

bootstrap_place_library_artifacts(glfw)
bootstrap_place_library_artifacts(glad)
bootstrap_place_library_artifacts(imgui)

add_custom_target(bootstrap_copy_glad_headers ALL
    COMMAND "${CMAKE_COMMAND}" -E copy_directory
        "${BOOTSTRAP_GLAD_GENERATED_DIR}/include/glad"
        "${BOOTSTRAP_EXTERNAL_INCLUDE_DIR}/glad"
    COMMAND "${CMAKE_COMMAND}" -E copy_directory
        "${BOOTSTRAP_GLAD_GENERATED_DIR}/include/KHR"
        "${BOOTSTRAP_EXTERNAL_INCLUDE_DIR}/KHR"
    DEPENDS glad
)

file(COPY "${glfw_SOURCE_DIR}/include/GLFW" DESTINATION "${BOOTSTRAP_EXTERNAL_INCLUDE_DIR}")
file(COPY "${glm_SOURCE_DIR}/glm" DESTINATION "${BOOTSTRAP_EXTERNAL_INCLUDE_DIR}")

file(MAKE_DIRECTORY
    "${BOOTSTRAP_EXTERNAL_INCLUDE_DIR}/imgui"
    "${BOOTSTRAP_EXTERNAL_INCLUDE_DIR}/imgui/backends"
)

file(COPY
    "${imgui_source_SOURCE_DIR}/imconfig.h"
    "${imgui_source_SOURCE_DIR}/imgui.h"
    "${imgui_source_SOURCE_DIR}/imgui_internal.h"
    DESTINATION "${BOOTSTRAP_EXTERNAL_INCLUDE_DIR}"
)

file(COPY
    "${imgui_source_SOURCE_DIR}/imconfig.h"
    "${imgui_source_SOURCE_DIR}/imgui.h"
    "${imgui_source_SOURCE_DIR}/imgui_internal.h"
    DESTINATION "${BOOTSTRAP_EXTERNAL_INCLUDE_DIR}/imgui"
)

file(COPY
    "${imgui_source_SOURCE_DIR}/backends/imgui_impl_glfw.h"
    "${imgui_source_SOURCE_DIR}/backends/imgui_impl_opengl3.h"
    "${imgui_source_SOURCE_DIR}/backends/imgui_impl_opengl3_loader.h"
    DESTINATION "${BOOTSTRAP_EXTERNAL_INCLUDE_DIR}"
)

file(COPY
    "${imgui_source_SOURCE_DIR}/backends/imgui_impl_glfw.h"
    "${imgui_source_SOURCE_DIR}/backends/imgui_impl_opengl3.h"
    "${imgui_source_SOURCE_DIR}/backends/imgui_impl_opengl3_loader.h"
    DESTINATION "${BOOTSTRAP_EXTERNAL_INCLUDE_DIR}/imgui/backends"
)
