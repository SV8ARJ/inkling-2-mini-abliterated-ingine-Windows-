# ingine-serve: the server binary. --fake needs only ingine_serve; --engine needs the model (ingine_model).
add_executable(ingine-serve main.cpp)
if(WIN32)
  add_custom_target(ingine-server-version
    COMMAND ${CMAKE_COMMAND} "-DCOUNTER_FILE=${PROJECT_SOURCE_DIR}/../.arj-build-counter"
            "-DHEADER_FILE=${CMAKE_CURRENT_BINARY_DIR}/arj_version.h"
            -P "${PROJECT_SOURCE_DIR}/cmake/ArjVersion.cmake"
    BYPRODUCTS "${CMAKE_CURRENT_BINARY_DIR}/arj_version.h"
    VERBATIM)
  add_dependencies(ingine-serve ingine-server-version)
  target_include_directories(ingine-serve PRIVATE "${CMAKE_CURRENT_BINARY_DIR}")
endif()
ingine_internal_includes(ingine-serve)
target_link_libraries(ingine-serve PRIVATE ingine_serve)
if(TARGET ingine_model)
  target_link_libraries(ingine-serve PRIVATE ingine_model)
  target_compile_definitions(ingine-serve PRIVATE INGINE_WITH_MODEL=1)
else()
  message(STATUS "ingine-serve: ingine_model not in this tree; building --fake only")
endif()
