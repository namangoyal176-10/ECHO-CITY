set(raven_asset "${CMAKE_CURRENT_SOURCE_DIR}/assets/characters/raven.glb")
set_property(DIRECTORY APPEND PROPERTY CMAKE_CONFIGURE_DEPENDS "${raven_asset}")
file(READ "${raven_asset}" raven_hex HEX)
string(REGEX REPLACE "(..)" "0x\\1," raven_bytes "${raven_hex}")
file(CONFIGURE OUTPUT "${CMAKE_CURRENT_BINARY_DIR}/echocity_raven_glb.inc" CONTENT "@raven_bytes@" @ONLY)
file(GLOB showcase_files CONFIGURE_DEPENDS "${CMAKE_CURRENT_SOURCE_DIR}/assets/showcase/*.glb"
                                            "${CMAKE_CURRENT_SOURCE_DIR}/assets/showcase/*.jpg")
set_property(DIRECTORY APPEND PROPERTY CMAKE_CONFIGURE_DEPENDS ${showcase_files})
set(showcase_declarations "")
set(showcase_entries "")
set(showcase_index 0)
foreach(file IN LISTS showcase_files)
  get_filename_component(name "${file}" NAME)
  file(READ "${file}" encoded HEX)
  string(REGEX REPLACE "(..)" "0x\\1," bytes "${encoded}")
  string(APPEND showcase_declarations "constexpr unsigned char payload_${showcase_index}[]{${bytes}};
")
  string(APPEND showcase_entries "Blob{\"${name}\",payload_${showcase_index}},
")
  math(EXPR showcase_index "${showcase_index}+1")
endforeach()
file(CONFIGURE OUTPUT "${CMAKE_CURRENT_BINARY_DIR}/echocity_showcase_data.inc"
     CONTENT "@showcase_declarations@
constexpr std::array showcase_blobs{@showcase_entries@};
" @ONLY)
add_library(echocity_characters STATIC skeleton.cpp raven_asset.cpp showcase_assets.cpp)
target_include_directories(echocity_characters PRIVATE "${CMAKE_CURRENT_BINARY_DIR}")
target_link_libraries(echocity_characters PUBLIC lam_three_rl raylib)
lam_target_defaults(echocity_characters)

lam_add_game(NAME EchoCity SOURCES main.cpp weapons_view.cpp echo_display.cpp mobile_ui.cpp crew.cpp city.cpp city_expansion.cpp interior_city.cpp art.cpp raven.cpp interface.cpp soundscape.cpp
  DEPS lam_three_rl lam_platform raylib echocity_characters
  SIM_LIBRARY echocity_sim SIM_SOURCES combat.cpp character_style.cpp gameplay.cpp operations.cpp exploration.cpp audio_model.cpp interiors.cpp journal.cpp security.cpp echo_vision.cpp mobile.cpp save_writer.cpp SIM_DEPS lam_three)
target_include_directories(echocity_sim PUBLIC ${CMAKE_CURRENT_SOURCE_DIR})
if(LAM_BUILD_TESTS)
  add_test(NAME echocity_rig_smoke COMMAND EchoCity --headless --step --smoke --include-pose --frames 180 --mute)
  set_tests_properties(echocity_rig_smoke PROPERTIES LABELS "three;smoke" TIMEOUT 15)
  lam_add_test(MODULE three NAME echocity_character_tests SOURCES tests/character_test.cpp raven.cpp
    DEPS echocity_characters echocity_sim)
  add_test(NAME echocity_helix_smoke COMMAND EchoCity --headless --step --helix-smoke --frames 1800 --mute)
  add_test(NAME echocity_headless COMMAND EchoCity --headless --smoke --frames 180)
  add_test(NAME echocity_combat_smoke COMMAND EchoCity --headless --step --combat-smoke --frames 300 --mute)
  add_test(NAME echocity_echo_smoke COMMAND EchoCity --headless --echo-smoke --frames 150)
  set_tests_properties(echocity_headless echocity_helix_smoke echocity_echo_smoke echocity_combat_smoke PROPERTIES LABELS "three;smoke" TIMEOUT 15)
  lam_add_test(MODULE three NAME echocity_operations_tests SOURCES tests/operations_test.cpp DEPS echocity_sim)
  lam_add_test(MODULE three NAME echocity_combat_tests SOURCES tests/combat_test.cpp DEPS echocity_sim)
  lam_add_test(MODULE three NAME echocity_gameplay_tests SOURCES tests/gameplay_test.cpp DEPS echocity_sim)
  lam_add_test(MODULE three NAME echocity_mobile_tests SOURCES tests/mobile_test.cpp DEPS echocity_sim)

  lam_add_test(MODULE three NAME echocity_echo_tests SOURCES tests/echo_test.cpp DEPS echocity_sim)
  lam_add_test(MODULE three NAME echocity_security_tests SOURCES tests/security_test.cpp DEPS echocity_sim)
  lam_add_test(MODULE three NAME echocity_world_tests SOURCES tests/world_test.cpp city.cpp city_expansion.cpp interior_city.cpp art.cpp crew.cpp soundscape.cpp DEPS echocity_sim echocity_characters lam_three_rl raylib)
endif()

if(ANDROID)
  set(ECHOCITY_ANDROID_VERSION "local" CACHE STRING "Android package version")
  set(ECHOCITY_BUILD_REVISION "local" CACHE STRING "Packaged Git revision")
  target_compile_definitions(EchoCity PRIVATE ECHOCITY_ANDROID_VERSION="${ECHOCITY_ANDROID_VERSION}"
    ECHOCITY_BUILD_REVISION="${ECHOCITY_BUILD_REVISION}")
  target_sources(EchoCity PRIVATE android_bridge.cpp)
  target_link_options(EchoCity PRIVATE -u ANativeActivity_onCreate -Wl,--no-undefined)
else()
add_executable(echocity_pursuit_bench EXCLUDE_FROM_ALL
  ../../tools/echocity_pursuit_bench.cpp city.cpp city_expansion.cpp interior_city.cpp art.cpp crew.cpp soundscape.cpp)
target_include_directories(echocity_pursuit_bench PRIVATE $<TARGET_PROPERTY:raylib,INTERFACE_INCLUDE_DIRECTORIES>)
target_link_libraries(echocity_pursuit_bench PRIVATE echocity_sim echocity_characters lam_three_rl lam_platform)
endif()
