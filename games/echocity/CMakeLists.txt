lam_add_game(NAME EchoCity SOURCES main.cpp crew.cpp city.cpp interior_city.cpp art.cpp raven.cpp interface.cpp soundscape.cpp
  DEPS lam_three_rl lam_platform raylib
  SIM_LIBRARY echocity_sim SIM_SOURCES gameplay.cpp exploration.cpp audio_model.cpp interiors.cpp security.cpp SIM_DEPS lam_three)
target_include_directories(echocity_sim PUBLIC ${CMAKE_CURRENT_SOURCE_DIR})
if(LAM_BUILD_TESTS)
  add_test(NAME echocity_headless COMMAND EchoCity --headless --smoke --frames 180)
  set_tests_properties(echocity_headless PROPERTIES LABELS "three;smoke" TIMEOUT 15)
  lam_add_test(MODULE three NAME echocity_gameplay_tests SOURCES tests/gameplay_test.cpp DEPS echocity_sim)
  lam_add_test(MODULE three NAME echocity_security_tests SOURCES tests/security_test.cpp DEPS echocity_sim)
  lam_add_test(MODULE three NAME echocity_world_tests SOURCES tests/world_test.cpp city.cpp interior_city.cpp art.cpp crew.cpp soundscape.cpp DEPS echocity_sim lam_three_rl raylib)
endif()
