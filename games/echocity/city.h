#pragma once

#include "art.h"
#include "exploration.h"
#include "interiors.h"

#include <cstddef>
#include <vector>

namespace echo {

struct DoorFixture {
    Door motion;
    lam::Entity model;
};

struct LiftFixture {
    Lift motion;
    lam::Entity platform;
    std::array<lam::Entity,2> gates;
};

struct LightFixture {
    bool on=true;
    std::vector<lam::Entity> panels;
};

inline constexpr Vec3 practice_checkpoint{34,0,56};

struct City {
    bool practice=false;
    std::vector<Action> actions;
    std::vector<lam::Entity> action_models;
    std::vector<LiftFixture> lifts;
    std::array<LightFixture,building_plans.size()> interior_lights;
    std::size_t interior_rooms=0;
    std::size_t interior_floors=0;
    std::size_t interior_stairs=0;
    std::vector<Vec3> stair_markers;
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

void attach_action(City &city,Action action,lam::Entity model={});
void install_interiors(lam::World &world,const Art &art,City &city);
City build_city(lam::World &world, const Art &art,bool practice=false);

} // namespace echo
