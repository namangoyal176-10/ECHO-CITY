#pragma once

#include "art.h"
#include "gameplay.h"

#include <array>

namespace echo {

// Gameplay supplies a presentation pose independently of the current procedural mesh kit.
struct RavenPose {
    lam::three::Vec3 feet;
    float yaw, height;
    const lam::three::CharacterBody &body;
    const OperatorState &state;
    double time;
    bool visible;
    float ground;
};

class Raven {
public:
    void create(lam::World &world, const Art &art);
    void pose(lam::World &world,const RavenPose &frame) const;
private:
    std::array<lam::Entity, 32> armor_{};
    lam::Entity shadow_{};
};

} // namespace echo
