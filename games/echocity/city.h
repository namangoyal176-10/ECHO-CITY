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

struct CityChunk {
    bool resident=false, interior_resident=false;
    std::vector<lam::Entity> meshes, interior;
    std::vector<lam::Entity> road_surfaces, reflections;
};

struct CircuitFixture {
    unsigned difficulty, seed, token, reward;
    bool relay_network=false;
    bool machine_network=false;
};

struct City {
    bool practice=false,training=false;
    bool expanded=false;
    Art expansion_art{};
    Weather surface_weather=Weather::Clear;
    Vec3 stream_position{};
    bool has_stream_position=false;
    std::array<CityChunk,city_districts.size()> chunks;
    std::vector<Action> actions;
    std::vector<Ladder> ladders;
    std::vector<CircuitFixture> circuits;
    lam::Entity relay_camera{}, relay_light{}, machine_light{}, annex_light{};
    bool relay_installed=false;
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
    std::vector<lam::Entity> blackout_lamps;
    std::vector<lam::three::Bounds> solids;
    std::size_t buildings = 0;
    std::size_t vehicles = 0;
    std::size_t meshes = 0;
};

void attach_action(City &city,Action action,lam::Entity model={});
void install_interiors(lam::World &world,const Art &art,City &city);
City build_city(lam::World &world, const Art &art,bool practice=false,bool expand=true,bool training=false);
void install_city_expansion(lam::World &world,const Art &art,City &city);
void stream_city(lam::World &world,City &city,Vec3 position,Weather weather=Weather::Clear);

} // namespace echo
