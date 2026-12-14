#pragma once

#include <cstddef>
#include <vector>

#include <lam/three/renderer.h>

namespace echo {

struct City {
    std::vector<lam::three::Bounds> solids;
    std::size_t buildings = 0;
    std::size_t meshes = 0;
};

City build_city(lam::World &world, lam::three::Renderer &renderer, lam::three::MeshId cube);

} // namespace echo
