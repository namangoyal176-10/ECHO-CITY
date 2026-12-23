#pragma once

#include <algorithm>

namespace echo {

struct HudLane {
    int left, width;
};

// The desktop HUD has independent left, center and right columns.
constexpr HudLane desktop_center_lane(int viewport) {
    constexpr int left=267, right=176;
    return {left,std::max(0,viewport-left-right)};
}

} // namespace echo
