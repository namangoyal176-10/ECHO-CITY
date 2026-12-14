#pragma once

#include "gameplay.h"

#include <lam/three/renderer.h>
#include <raylib.h>

namespace echo {

enum class MenuItem { Resume, Quit };
struct PauseLayout {
    Rectangle panel;
    Rectangle resume;
    Rectangle quit;
};

PauseLayout pause_layout(int width, int height);
void draw_interface(const OperatorState &state, const lam::three::CharacterBody &body,
                    lam::three::ViewMode camera, lam::three::RenderStats stats, unsigned long long ticks,
                    bool debug, bool paused, bool low_quality, bool muted, float sensitivity, MenuItem selected);

} // namespace echo
