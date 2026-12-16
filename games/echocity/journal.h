#pragma once
#include "interiors.h"

namespace echo {

struct Objective {
    std::string_view instruction;
    std::optional<Vec3> point;
};

std::string_view journal_title(TrackedMission mission);
Objective journal_objective(TrackedMission mission,const Expedition &state,const Exploration &map,
                            std::span<const Action> actions,bool practice=false);
Vec3 navigation_point(Vec3 feet,Vec3 destination);
float objective_distance(Vec3 from,Vec3 to);

} // namespace echo
