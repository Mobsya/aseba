# emacs: -*- CMake -*-
# kate: replace-tabs off; tab-width 4; indent-width 4; tab-indents true; indent-mode normal
# vim: ts=4:sw=4:noexpandtab

if(APPLE AND NOT IOS)
if(OSX15)
		set(CMAKE_OSX_DEPLOYMENT_TARGET "10.15" CACHE STRING "Minimum osx version")
	else()
		set(CMAKE_OSX_DEPLOYMENT_TARGET "10.12" CACHE STRING "Minimum osx version")
	endif()
endif()

cmake_policy(SET CMP0071 NEW)
cmake_policy(SET CMP0020 NEW)
cmake_policy(SET CMP0054 NEW)
cmake_policy(SET CMP0003 NEW)
cmake_policy(SET CMP0011 NEW)
cmake_policy(SET CMP0007 NEW)
cmake_policy(SET CMP0023 NEW)

project(ThymioSuite)
set (CMAKE_PROJECT_VERSION 2.0)
set (CMAKE_PROJECT_VERSION_MAJOR 2)
set (CMAKE_PROJECT_VERSION_MINOR 0)
set(OpenGL_GL_PREFERENCE GLVND)

option(BUILD_THYMIO_DEVICE_MANAGER_ONLY "Configure only the non-Qt thymio-device-manager build" OFF)
option(MOBSYA_TDM_USE_EXTERNAL_LIBUSB "Use an externally provided libusb only for thymio-device-manager" OFF)

set(MOBSYA_TDM_LIBUSB_ROOT "" CACHE PATH "Root directory of an external libusb installation used only by thymio-device-manager")
set(MOBSYA_TDM_LIBUSB_INCLUDE_DIR "" CACHE PATH "Include directory for an external libusb used only by thymio-device-manager")
set(MOBSYA_TDM_LIBUSB_LIBRARY "" CACHE FILEPATH "Library file for an external libusb used only by thymio-device-manager")

function(mobsya_read_libusb_source_version out_var version_header nano_header)
    if(NOT EXISTS "${version_header}")
        set(${out_var} "" PARENT_SCOPE)
        return()
    endif()

    file(STRINGS "${version_header}" _libusb_version_lines REGEX "^#define LIBUSB_(MAJOR|MINOR|MICRO|NANO|RC) ")

    if(EXISTS "${nano_header}")
        file(STRINGS "${nano_header}" _libusb_nano_lines REGEX "^#define LIBUSB_NANO ")
        list(APPEND _libusb_version_lines ${_libusb_nano_lines})
    endif()

    set(_libusb_major "")
    set(_libusb_minor "")
    set(_libusb_micro "")
    set(_libusb_nano "0")
    set(_libusb_rc "")

    foreach(_line IN LISTS _libusb_version_lines)
        if(_line MATCHES "^#define LIBUSB_MAJOR ([0-9]+)$")
            set(_libusb_major "${CMAKE_MATCH_1}")
        elseif(_line MATCHES "^#define LIBUSB_MINOR ([0-9]+)$")
            set(_libusb_minor "${CMAKE_MATCH_1}")
        elseif(_line MATCHES "^#define LIBUSB_MICRO ([0-9]+)$")
            set(_libusb_micro "${CMAKE_MATCH_1}")
        elseif(_line MATCHES "^#define LIBUSB_NANO ([0-9]+)$")
            set(_libusb_nano "${CMAKE_MATCH_1}")
        elseif(_line MATCHES "^#define LIBUSB_RC \"([^\"]*)\"$")
            set(_libusb_rc "${CMAKE_MATCH_1}")
        endif()
    endforeach()

    if(_libusb_major STREQUAL "" OR _libusb_minor STREQUAL "" OR _libusb_micro STREQUAL "")
        set(${out_var} "" PARENT_SCOPE)
        return()
    endif()

    set(${out_var} "${_libusb_major}.${_libusb_minor}.${_libusb_micro}.${_libusb_nano}${_libusb_rc}" PARENT_SCOPE)
endfunction()

function(mobsya_probe_libusb_runtime_version out_var include_dirs library_file)
    if(NOT library_file OR NOT EXISTS "${library_file}")
        set(${out_var} "" PARENT_SCOPE)
        return()
    endif()

    set(_libusb_probe_dir "${CMAKE_BINARY_DIR}/generated/tdm_libusb/version_probe")
    file(MAKE_DIRECTORY "${_libusb_probe_dir}")
    set(_libusb_probe_source "${_libusb_probe_dir}/main.c")
    file(WRITE "${_libusb_probe_source}" "#include <stdio.h>\n#include <libusb/libusb.h>\nint main(void) {\n    const struct libusb_version* version = libusb_get_version();\n    if(!version) return 1;\n    printf(\"%u.%u.%u.%u%s\", version->major, version->minor, version->micro, version->nano, version->rc);\n    return 0;\n}\n")

    set(_libusb_probe_includes ${include_dirs})
    string(REPLACE ";" "\\;" _libusb_probe_includes "${_libusb_probe_includes}")

    try_run(_libusb_run_result _libusb_compile_result
        "${_libusb_probe_dir}/build"
        "${_libusb_probe_source}"
        CMAKE_FLAGS "-DINCLUDE_DIRECTORIES=${_libusb_probe_includes}"
        LINK_LIBRARIES "${library_file}"
        RUN_OUTPUT_VARIABLE _libusb_run_output)

    if(_libusb_compile_result AND _libusb_run_result EQUAL 0)
        string(STRIP "${_libusb_run_output}" _libusb_run_output)
        set(${out_var} "${_libusb_run_output}" PARENT_SCOPE)
    else()
        set(${out_var} "" PARENT_SCOPE)
    endif()
endfunction()


add_compile_options("$<$<C_COMPILER_ID:MSVC>:/utf-8>")
add_compile_options("$<$<CXX_COMPILER_ID:MSVC>:/utf-8>")

if(APPLE)
    add_compile_definitions(_LIBCPP_ENABLE_CXX17_REMOVED_UNARY_BINARY_FUNCTION)
    add_compile_options("$<$<COMPILE_LANGUAGE:CXX>:-Wno-enum-constexpr-conversion>")
endif()



if(IOS)
    if(IOS_ARCHIVE_BUILD)
        set(CMAKE_XCODE_ATTRIBUTE_INSTALL_PATH "")
        set(CMAKE_ARCHIVE_OUTPUT_DIRECTORY "${PROJECT_BINARY_DIR}/bin/libraries")
    endif()
endif()

# ensure a minimal version of CMake
cmake_minimum_required(VERSION 3.13)
include(InstallRequiredSystemLibraries)

# additional CMake modules
set(CMAKE_MODULE_PATH ${CMAKE_MODULE_PATH} ${PROJECT_SOURCE_DIR}/CMakeModules)

include(CMakeModules/ParseVersion.cmake)
include(CMakeModules/cpp_features.cmake)
include(CMakeModules/workarounds.cmake)
include(CMakeModules/aseba_conf.cmake)
include(CMakeModules/codesign.cmake)
if(NOT BUILD_THYMIO_DEVICE_MANAGER_ONLY)
    include(CMakeModules/deployqt.cmake)
endif()
include(CMakeModules/CMakeQuery.cmake)

if(NOT ANDROID)
    if(NOT IOS)
    include(CMakeModules/boost.cmake)
    if(NOT BUILD_THYMIO_DEVICE_MANAGER_ONLY)
        include(CMakeModules/enki.cmake)
    endif()
    endif()
    find_package(Threads REQUIRED)
endif()

if(ANDROID)
    set(CMAKE_MODULE_PATH ${CMAKE_MODULE_PATH} ${PROJECT_SOURCE_DIR}/android/qt-android-cmake/)
    include(android/qt-android-cmake/AddQtAndroidApk.cmake)
endif()

add_subdirectory(third_party/catch2 EXCLUDE_FROM_ALL)
add_subdirectory(third_party/libusb EXCLUDE_FROM_ALL)
add_subdirectory(third_party/spdlog EXCLUDE_FROM_ALL)
add_subdirectory(third_party/expected EXCLUDE_FROM_ALL)
add_subdirectory(third_party/fmt EXCLUDE_FROM_ALL)

add_library(tdm_libusb INTERFACE)
set(_tdm_libusb_version "")
if(MOBSYA_TDM_USE_EXTERNAL_LIBUSB)
    set(_tdm_libusb_include_dir "${MOBSYA_TDM_LIBUSB_INCLUDE_DIR}")
    set(_tdm_libusb_library "${MOBSYA_TDM_LIBUSB_LIBRARY}")

    if(MOBSYA_TDM_LIBUSB_ROOT)
        if(NOT _tdm_libusb_include_dir)
            find_path(_tdm_libusb_include_dir
                NAMES libusb/libusb.h libusb.h
                HINTS "${MOBSYA_TDM_LIBUSB_ROOT}" "${MOBSYA_TDM_LIBUSB_ROOT}/libusb" "${MOBSYA_TDM_LIBUSB_ROOT}/libusb/libusb"
                NO_DEFAULT_PATH)
        endif()

        if(NOT _tdm_libusb_include_dir)
            find_path(_tdm_libusb_include_dir
                NAMES libusb/libusb.h libusb.h
                HINTS "${MOBSYA_TDM_LIBUSB_ROOT}"
                PATH_SUFFIXES include include/libusb include/libusb-1.0 libusb libusb/libusb
                NO_DEFAULT_PATH)
        endif()

        if(NOT _tdm_libusb_library)
            find_library(_tdm_libusb_library
                NAMES usb-1.0 libusb-1.0 usb libusb
                HINTS "${MOBSYA_TDM_LIBUSB_ROOT}"
                PATH_SUFFIXES lib lib64 build build/lib build/libusb)
        endif()
    endif()

    if(NOT _tdm_libusb_include_dir)
        message(FATAL_ERROR "MOBSYA_TDM_USE_EXTERNAL_LIBUSB is ON but no libusb headers were found. Set MOBSYA_TDM_LIBUSB_ROOT or MOBSYA_TDM_LIBUSB_INCLUDE_DIR.")
    endif()

    if(NOT _tdm_libusb_library)
        message(FATAL_ERROR "MOBSYA_TDM_USE_EXTERNAL_LIBUSB is ON but no libusb library was found. Set MOBSYA_TDM_LIBUSB_ROOT or MOBSYA_TDM_LIBUSB_LIBRARY.")
    endif()

    set(MOBSYA_TDM_LIBUSB_INCLUDE_DIR "${_tdm_libusb_include_dir}" CACHE PATH "Include directory for an external libusb used only by thymio-device-manager" FORCE)
    set(MOBSYA_TDM_LIBUSB_LIBRARY "${_tdm_libusb_library}" CACHE FILEPATH "Library file for an external libusb used only by thymio-device-manager" FORCE)

    set(_tdm_libusb_probe_includes "${_tdm_libusb_include_dir}")
    if(EXISTS "${_tdm_libusb_include_dir}/libusb/libusb.h")
        target_include_directories(tdm_libusb INTERFACE "${_tdm_libusb_include_dir}")
    elseif(EXISTS "${_tdm_libusb_include_dir}/libusb.h")
        set(_tdm_libusb_compat_dir "${CMAKE_BINARY_DIR}/generated/tdm_libusb/include")
        file(MAKE_DIRECTORY "${_tdm_libusb_compat_dir}/libusb")
        file(GENERATE OUTPUT "${_tdm_libusb_compat_dir}/libusb/libusb.h" CONTENT "#pragma once\n#include <libusb.h>\n")
        target_include_directories(tdm_libusb INTERFACE "${_tdm_libusb_compat_dir}" "${_tdm_libusb_include_dir}")
        set(_tdm_libusb_probe_includes "${_tdm_libusb_compat_dir};${_tdm_libusb_include_dir}")
    elseif(EXISTS "${_tdm_libusb_include_dir}/libusb-1.0/libusb.h")
        set(_tdm_libusb_compat_dir "${CMAKE_BINARY_DIR}/generated/tdm_libusb/include")
        file(MAKE_DIRECTORY "${_tdm_libusb_compat_dir}/libusb")
        file(GENERATE OUTPUT "${_tdm_libusb_compat_dir}/libusb/libusb.h" CONTENT "#pragma once\n#include <libusb-1.0/libusb.h>\n")
        target_include_directories(tdm_libusb INTERFACE "${_tdm_libusb_compat_dir}" "${_tdm_libusb_include_dir}")
        set(_tdm_libusb_probe_includes "${_tdm_libusb_compat_dir};${_tdm_libusb_include_dir}")
    else()
        message(FATAL_ERROR "Unsupported libusb include layout at ${_tdm_libusb_include_dir}. Expected libusb/libusb.h, libusb.h, or libusb-1.0/libusb.h.")
    endif()

    target_link_libraries(tdm_libusb INTERFACE "${_tdm_libusb_library}")
    mobsya_probe_libusb_runtime_version(_tdm_libusb_version "${_tdm_libusb_probe_includes}" "${_tdm_libusb_library}")
    if(NOT _tdm_libusb_version)
        mobsya_read_libusb_source_version(_tdm_libusb_version
            "${_tdm_libusb_include_dir}/version.h"
            "${_tdm_libusb_include_dir}/version_nano.h")
    endif()
    if(NOT _tdm_libusb_version)
        mobsya_read_libusb_source_version(_tdm_libusb_version
            "${_tdm_libusb_include_dir}/libusb/version.h"
            "${_tdm_libusb_include_dir}/libusb/version_nano.h")
    endif()
    if(NOT _tdm_libusb_version AND MOBSYA_TDM_LIBUSB_ROOT)
        mobsya_read_libusb_source_version(_tdm_libusb_version
            "${MOBSYA_TDM_LIBUSB_ROOT}/libusb/libusb/version.h"
            "${MOBSYA_TDM_LIBUSB_ROOT}/libusb/libusb/version_nano.h")
    endif()
    if(_tdm_libusb_version)
        message(STATUS "thymio-device-manager will use external libusb ${_tdm_libusb_version}: ${_tdm_libusb_library}")
    else()
        message(STATUS "thymio-device-manager will use external libusb (version unknown): ${_tdm_libusb_library}")
    endif()
else()
    target_link_libraries(tdm_libusb INTERFACE libusb)
    mobsya_read_libusb_source_version(_tdm_libusb_version
        "${PROJECT_SOURCE_DIR}/third_party/libusb/libusb/libusb/version.h"
        "${PROJECT_SOURCE_DIR}/third_party/libusb/libusb/libusb/version_nano.h")
    if(_tdm_libusb_version)
        message(STATUS "thymio-device-manager will use vendored libusb ${_tdm_libusb_version}")
    else()
        message(STATUS "thymio-device-manager will use vendored libusb (version unknown)")
    endif()
endif()

if(NOT BUILD_THYMIO_DEVICE_MANAGER_ONLY)
    add_subdirectory(third_party/qtzeroconf EXCLUDE_FROM_ALL)
    add_subdirectory(third_party/qt-solutions EXCLUDE_FROM_ALL)
    add_subdirectory(third_party/quazip EXCLUDE_FROM_ALL)
endif()

SET(BUILD_SHARED_LIBS_CACHED ${BUILD_SHARED_LIBS} CACHE BOOL "" FORCE)
SET(BUILD_SHARED_LIBS OFF CACHE BOOL "" FORCE)
add_subdirectory(third_party/pugixml EXCLUDE_FROM_ALL)
SET(BUILD_SHARED_LIBS ${BUILD_SHARED_LIBS_CACHED} CACHE BOOL "" FORCE)
SET(RANGE_V3_TESTS OFF CACHE BOOL "" FORCE)
add_subdirectory(third_party/range-v3 EXCLUDE_FROM_ALL)

add_library(mpark_variant INTERFACE)
target_include_directories(mpark_variant INTERFACE
  $<BUILD_INTERFACE:${CMAKE_CURRENT_SOURCE_DIR}/third_party/mpark.variant/include>
  $<INSTALL_INTERFACE:include>)

if (ANDROID OR IOS)
    set(FLATBUFFERS_BUILD_FLATC OFF CACHE BOOL "FLATBUFFERS_BUILD_FLATC" FORCE)
endif()

set(FLATBUFFERS_BUILD_TESTS OFF CACHE BOOL "FLATBUFFERS_BUILD_TESTS" FORCE)
add_subdirectory(third_party/flatbuffers EXCLUDE_FROM_ALL)

if (NOT TARGET flatc)
    add_executable(flatc IMPORTED GENERATED)
    if(NOT IOS)
        include( ExternalProject )
        list(APPEND CMAKE_ARGS "-DFLATBUFFERS_BUILD_FLATLIB=OFF")
        list(APPEND CMAKE_ARGS "-DCMAKE_BUILD_TYPE=Release")
        list(APPEND CMAKE_ARGS "-DCMAKE_INSTALL_PREFIX=${CMAKE_CURRENT_BINARY_DIR}/flatc")

        ExternalProject_Add(flatc_build
        SOURCE_DIR ${PROJECT_SOURCE_DIR}/third_party/flatbuffers/
        CMAKE_ARGS "${CMAKE_ARGS}"
        BUILD_BYPRODUCTS ${CMAKE_CURRENT_BINARY_DIR}/flatc/bin/flatc
        PREFIX ${CMAKE_CURRENT_BINARY_DIR}/flatc
        )
        set_property(TARGET flatc PROPERTY IMPORTED_LOCATION ${CMAKE_CURRENT_BINARY_DIR}/flatc/bin/flatc)
        add_dependencies(flatc flatc_build)
    else()
        set_property(TARGET flatc PROPERTY IMPORTED_LOCATION $ENV{FLATC})
    endif()
endif()


# testing and defines
enable_testing()

set(CMAKE_RUNTIME_OUTPUT_DIRECTORY "${CMAKE_BINARY_DIR}/bin")
set(CMAKE_RUNTIME_OUTPUT_DIRECTORY_RELEASE "${CMAKE_BINARY_DIR}/bin")
set(CMAKE_RUNTIME_OUTPUT_DIRECTORY_DEBUG "${CMAKE_BINARY_DIR}/bin")

cmake_policy(SET CMP0020 NEW)

if(CREATE_QT_CONF_FILE)
    #create an qt.conf file
    file(WRITE ${CMAKE_BINARY_DIR}/bin/qt.conf "[Platforms]
	WindowsArguments = dpiawareness=0")
    install(FILES ${CMAKE_BINARY_DIR}/bin/qt.conf DESTINATION bin)
endif()



# Qt
if(NOT BUILD_THYMIO_DEVICE_MANAGER_ONLY)
    find_package(Qt5 OPTIONAL_COMPONENTS Core Gui Widgets OpenGL Network Concurrent Xml Svg Test LinguistTools Charts)

    if (NOT ANDROID AND NOT IOS)
        find_package(Qt5Help)
    endif()

    if (UNIX AND NOT APPLE AND NOT ANDROID)
        find_package(Qt5X11Extras)
        find_package(Qt5DBus)
    endif ()
endif()

# Zeroconf
if (NOT ANDROID AND NOT IOS)
    include(CMakeModules/zeroconf.cmake)
    add_subdirectory(third_party/aware)
endif()

# Aseba itself
set(LIB_INSTALL_DIR lib CACHE FILEPATH "Where to install libraries")
set(LIB_VERSION_MAJOR 3) # Must be bumped for incompatible ABI changes
set(LIB_VERSION_MINOR 0)
set(LIB_VERSION_PATCH 0)
set(LIB_VERSION_STRING ${LIB_VERSION_MAJOR}.${LIB_VERSION_MINOR}.${LIB_VERSION_PATCH})

find_package(Python3)

if(WIN32)
    include (MobsyaInstallRequiredSystemLibraries)
    add_subdirectory(third_party/bonjour)
    set(ASEBA_SOURCE_DIRECTORY "${PROJECT_SOURCE_DIR}")
    list(APPEND CMAKE_MODULE_PATH ${PROJECT_SOURCE_DIR}/windows)
    set(CPACK_MONOLITHIC_INSTALL 1)
    if("${CMAKE_SIZEOF_VOID_P}" STREQUAL "8")
        set(NSIS_DEFAULT_INSTALL_DIR "\$PROGRAMFILES64\\Thymio")
    else()
        set(NSIS_DEFAULT_INSTALL_DIR "\$PROGRAMFILES32\\Thymio")
    endif()

    configure_file(
        ${PROJECT_SOURCE_DIR}/windows/NSIS.definitions.nsh.in
        ${CMAKE_CURRENT_BINARY_DIR}/resources/NSIS.definitions.nsh
    )
endif()

set(CPACK_BUNDLE_NAME ThymioSuite)
set(CPACK_BUNDLE_PLIST ${PROJECT_SOURCE_DIR}/osx/Info.plist)
set(CPACK_BUNDLE_ICON ${PROJECT_SOURCE_DIR}/menu/osx/asebastudio.icns)


macro(install_symlink filepath sympath)
    install(CODE "execute_process(COMMAND ${CMAKE_COMMAND} -E create_symlink ${filepath} ${sympath})")
    install(CODE "message(\"-- Created symlink: ${sympath} -> ${filepath}\")")
endmacro(install_symlink)


SET(CPACK_PACKAGE_VERSION_MAJOR "${ASEBA_VERSION_MAJOR}")
SET(CPACK_PACKAGE_VERSION_MINOR "${ASEBA_VERSION_MINOR}")
SET(CPACK_PACKAGE_VERSION_PATCH "${ASEBA_VERSION_PATCH}")
include(CPack)

add_subdirectory(aseba)

if(NOT ANDROID AND NOT IOS)
    if(NOT BUILD_THYMIO_DEVICE_MANAGER_ONLY)
        add_subdirectory(js)
    endif()
endif()

if(NOT ANDROID AND NOT IOS)
    # Unit tests
    if(NOT BUILD_THYMIO_DEVICE_MANAGER_ONLY)
        add_subdirectory(tests)
    endif()
endif()


# User entries
if (UNIX)
    if(NOT BUILD_THYMIO_DEVICE_MANAGER_ONLY)
        add_subdirectory(menu)
    endif()
endif()

find_package(Python3)
if(Python3_EXECUTABLE AND NOT BUILD_THYMIO_DEVICE_MANAGER_ONLY)
    find_package(Qt5LinguistTools REQUIRED)
    configure_file(
        "${PROJECT_SOURCE_DIR}/maintainer/translations/langs.py"
        "${CMAKE_CURRENT_BINARY_DIR}/langs.py")
    add_custom_target("update-trads")
    add_custom_command(TARGET "update-trads" COMMAND ${Python3_EXECUTABLE} ${CMAKE_CURRENT_BINARY_DIR}/langs.py)
endif()

if(FLAT_PACK_BUILD)
    SET(MOBSYA_WEBAPPS_ROOT_DIR "share/")
endif()

if(NOT IOS)
if(EXISTS ${PROJECT_SOURCE_DIR}/scratch/index.html)
    install(DIRECTORY ${CMAKE_CURRENT_SOURCE_DIR}/scratch/ DESTINATION "${MOBSYA_WEBAPPS_ROOT_DIR}scratch")
    file(COPY ${CMAKE_CURRENT_SOURCE_DIR}/scratch/ DESTINATION "${CMAKE_RUNTIME_OUTPUT_DIRECTORY}/${MOBSYA_WEBAPPS_ROOT_DIR}scratch")
endif()
if(EXISTS ${PROJECT_SOURCE_DIR}/thymio_blockly/index.html)
    install(DIRECTORY ${CMAKE_CURRENT_SOURCE_DIR}/thymio_blockly/ DESTINATION "${MOBSYA_WEBAPPS_ROOT_DIR}thymio_blockly")
    file(COPY ${CMAKE_CURRENT_SOURCE_DIR}/thymio_blockly/ DESTINATION "${CMAKE_RUNTIME_OUTPUT_DIRECTORY}/${MOBSYA_WEBAPPS_ROOT_DIR}thymio_blockly")
endif()
if(EXISTS ${PROJECT_SOURCE_DIR}/vpl3-thymio-suite/index.html)
    install(DIRECTORY ${CMAKE_CURRENT_SOURCE_DIR}/vpl3-thymio-suite/ DESTINATION "${MOBSYA_WEBAPPS_ROOT_DIR}vpl3-thymio-suite")
    file(COPY ${CMAKE_CURRENT_SOURCE_DIR}/vpl3-thymio-suite/ DESTINATION "${CMAKE_RUNTIME_OUTPUT_DIRECTORY}/${MOBSYA_WEBAPPS_ROOT_DIR}vpl3-thymio-suite")
endif()
endif() #NOT IOS
