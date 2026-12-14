#pragma once

#include "art.h"

#include <cstddef>
#include <vector>

namespace echo {

struct City {
    std::vector<lam::three::Bounds> solids;
    std::size_t buildings = 0;
    std::size_t vehicles = 0;
    std::size_t meshes = 0;
};

City build_city(lam::World &world, const Art &art);

} // namespace echo
