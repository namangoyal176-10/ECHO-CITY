# The CPU simulation has no raylib dependency. The renderer owns native graphics resources.
set(LAM_PCH OFF)
lam_add_module(NAME three SOURCES scene.cpp DEPS lam_ecs)
lam_add_backend(NAME three SOURCES renderer.cpp DEPS lam_platform)
