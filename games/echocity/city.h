#pragma once

#include "art.h"
#include "exploration.h"

#include <cstddef>
#include <vector>

namespace echo {

struct DoorFixture {
    Door motion;
    lam::Entity model;
};

struct City {
    CollisionGrid collision;
    std::vector<Bounds> roads;
    std::vector<DoorFixture> doors;
    std::vector<lam::Entity> damaged_lights;
    std::vector<lam::Entity> sparks;
    std::vector<lam::three::Bounds> solids;
    std::size_t buildings = 0;
    std::size_t vehicles = 0;
    std::size_t meshes = 0;
};

City build_city(lam::World &world, const Art &art);

} // namespace echo
