#pragma once

#include "art.h"
#include "gameplay.h"

#include <array>

namespace echo {

class Raven {
public:
    void create(lam::World &world, const Art &art);
    void pose(lam::World &world, lam::three::Vec3 feet, float yaw, float height,
              const lam::three::CharacterBody &body, const OperatorState &state,
              double time,bool visible,float ground) const;
private:
    std::array<lam::Entity, 32> armor_{};
    lam::Entity shadow_{};
};

} // namespace echo
