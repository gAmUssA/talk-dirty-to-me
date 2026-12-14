cmake_minimum_required(VERSION 3.31)
project(GigaAMRuntime LANGUAGES C CXX)

include(FetchContent)
set(CMAKE_ARCHIVE_OUTPUT_DIRECTORY "${CMAKE_BINARY_DIR}/lib")
set(TRANSCRIBE_BUILD_SHARED OFF CACHE BOOL "" FORCE)
set(TRANSCRIBE_BUILD_TESTS OFF CACHE BOOL "" FORCE)
set(TRANSCRIBE_BUILD_EXAMPLES OFF CACHE BOOL "" FORCE)
set(TRANSCRIBE_INSTALL OFF CACHE BOOL "" FORCE)
set(TRANSCRIBE_METAL ON CACHE BOOL "" FORCE)
set(GGML_NATIVE OFF CACHE BOOL "" FORCE)
set(GGML_CCACHE OFF CACHE BOOL "" FORCE)
set(GGML_CPU_KLEIDIAI OFF CACHE BOOL "" FORCE)

# Review transcribe.cpp 0.6.0 and its bundled licenses monthly and before each release.
FetchContent_Declare(transcribe_cpp
    URL https://codeload.github.com/handy-computer/transcribe.cpp/tar.gz/fcdf11ce393741db1bf7a84c9d3b6d74c6684866
    URL_HASH SHA256=2549f11a50447b95db742844b0c1f7c9eb4a9fa9408aa23ff800e34aa7a1a8a2
    TLS_VERIFY ON
)
FetchContent_MakeAvailable(transcribe_cpp)

# Upstream expects its own project to be the root when resolving the public headers.
target_include_directories(transcribe PRIVATE "${transcribe_cpp_SOURCE_DIR}/include")
target_compile_definitions(transcribe PRIVATE ACCELERATE_NEW_LAPACK)
configure_file("${transcribe_cpp_SOURCE_DIR}/include/transcribe.h" include/transcribe.h COPYONLY)
configure_file(module.modulemap include/module.modulemap COPYONLY)
