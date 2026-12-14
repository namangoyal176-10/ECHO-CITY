#pragma once

#include <lam/three/renderer.h>

namespace echo {

struct Art {
    lam::three::MeshId box, armor, slope, plane;
    lam::three::TextureId asphalt, paving, cyan_facade, violet_facade, industrial_facade, sign, shadow;
};

Art make_art(lam::three::Renderer &renderer, bool graphics);

} // namespace echo
