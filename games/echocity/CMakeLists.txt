lam_add_game(NAME EchoCity SOURCES main.cpp echo_display.cpp mobile_ui.cpp crew.cpp city.cpp city_expansion.cpp interior_city.cpp art.cpp raven.cpp interface.cpp soundscape.cpp
  DEPS lam_three_rl lam_platform raylib
  SIM_LIBRARY echocity_sim SIM_SOURCES gameplay.cpp exploration.cpp audio_model.cpp interiors.cpp journal.cpp security.cpp echo_vision.cpp mobile.cpp save_writer.cpp SIM_DEPS lam_three)
target_include_directories(echocity_sim PUBLIC ${CMAKE_CURRENT_SOURCE_DIR})
if(LAM_BUILD_TESTS)
  add_test(NAME echocity_headless COMMAND EchoCity --headless --smoke --frames 180)
  add_test(NAME echocity_echo_smoke COMMAND EchoCity --headless --echo-smoke --frames 150)
  set_tests_properties(echocity_headless echocity_echo_smoke PROPERTIES LABELS "three;smoke" TIMEOUT 15)
  lam_add_test(MODULE three NAME echocity_gameplay_tests SOURCES tests/gameplay_test.cpp DEPS echocity_sim)
  lam_add_test(MODULE three NAME echocity_mobile_tests SOURCES tests/mobile_test.cpp DEPS echocity_sim)

  lam_add_test(MODULE three NAME echocity_echo_tests SOURCES tests/echo_test.cpp DEPS echocity_sim)
  lam_add_test(MODULE three NAME echocity_security_tests SOURCES tests/security_test.cpp DEPS echocity_sim)
  lam_add_test(MODULE three NAME echocity_world_tests SOURCES tests/world_test.cpp city.cpp city_expansion.cpp interior_city.cpp art.cpp crew.cpp soundscape.cpp DEPS echocity_sim lam_three_rl raylib)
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
target_link_libraries(echocity_pursuit_bench PRIVATE echocity_sim lam_three_rl lam_platform)
endif()
