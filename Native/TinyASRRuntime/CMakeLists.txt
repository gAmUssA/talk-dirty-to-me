cmake_minimum_required(VERSION 3.31)
project(TinyASRRuntime LANGUAGES NONE)
find_package(Git REQUIRED)
find_program(CARGO cargo REQUIRED)

# The repository also hosts the full multilingual model collection. Fetch only the build inputs.
set(revision c2e03f26442ab2e4b9e14c3919a85eede2f86d84)
set(source "${CMAKE_BINARY_DIR}/tinyasr-${revision}")
if(NOT EXISTS "${source}/.fetched")
    execute_process(COMMAND "${GIT_EXECUTABLE}" init -q "${source}" COMMAND_ERROR_IS_FATAL ANY)
    function(source_git)
        execute_process(COMMAND "${GIT_EXECUTABLE}" -C "${source}" ${ARGN} COMMAND_ERROR_IS_FATAL ANY)
    endfunction()
    source_git(config --local remote.origin.url https://github.com/dkaraush/tinyasr.git)
    source_git(fetch --quiet --depth=1 --no-tags --filter=blob:none origin "${revision}")
    source_git(checkout --quiet "${revision}" -- Cargo.toml LICENSE include src)
    file(TOUCH "${source}/.fetched")
endif()

# Review the revision, C ABI, license and digest together each month and before a release.
file(GLOB_RECURSE inputs LIST_DIRECTORIES false RELATIVE "${source}"
    "${source}/include/*" "${source}/src/*" "${source}/build.rs" "${source}/Cargo.toml" "${source}/LICENSE")
list(SORT inputs)
set(manifest "")
foreach(path IN LISTS inputs)
    file(SHA256 "${source}/${path}" digest)
    string(APPEND manifest "${path} ${digest}\n")
endforeach()
string(SHA256 actual "${manifest}")
if(NOT actual STREQUAL "d8dbc630990876650bbd1919620097ef42eb17a0d680a7adb30512868e668533")
    message(FATAL_ERROR "Unexpected TinyASR sources. Remove ${source} and run make runtime again.")
endif()

configure_file("${source}/include/tinyasr.h" include/tinyasr.h COPYONLY)
configure_file("${source}/include/tinylid.h" include/tinylid.h COPYONLY)
configure_file(module.modulemap include/module.modulemap COPYONLY)
file(READ "${source}/LICENSE" upstream_license)
file(READ "${CMAKE_CURRENT_LIST_DIR}/../../Resources/TinyASR-Licenses.txt" notices)
string(FIND "${notices}" "${upstream_license}" license_offset)
if(license_offset LESS 0 OR NOT notices MATCHES "${revision}")
    message(FATAL_ERROR "Update Resources/TinyASR-Licenses.txt for the pinned TinyASR revision.")
endif()

add_custom_target(tinyasr ALL
    COMMAND "${CMAKE_COMMAND}" -E env MACOSX_DEPLOYMENT_TARGET=15.0
        "${CARGO}" build --lib --release --offline --features c-api
        --target aarch64-apple-darwin --target-dir "${CMAKE_BINARY_DIR}/target"
    COMMAND "${CMAKE_COMMAND}" -E copy_if_different
        "${CMAKE_BINARY_DIR}/target/aarch64-apple-darwin/release/libtinyasr.a"
        "${CMAKE_BINARY_DIR}/libtinyasr.a"
    WORKING_DIRECTORY "${source}"
    VERBATIM
)
