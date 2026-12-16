#pragma once

#include <array>
#include <memory>
#include <lam/three/renderer.h>

namespace echo {

struct ShowcaseAssets;

struct Art {
    lam::three::MeshId box, armor, slope, plane, actuator, duct;
    lam::three::TextureId asphalt, paving, cyan_facade, violet_facade, industrial_facade, sign, shadow, reflection, rail_sign, dispatch_sign;
    std::array<lam::three::TextureId,8> district_signs{};
    std::shared_ptr<ShowcaseAssets> showcase;
};

Art make_art(lam::three::Renderer &renderer, bool graphics);

} // namespace echo
