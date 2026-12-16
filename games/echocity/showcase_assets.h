#pragma once

#include "skeleton.h"

#include <array>

namespace echo {

std::span<const unsigned char> visual_blob(std::string_view name);

struct ScenePiece {
    lam::three::MeshId mesh;
    lam::three::Material material;
};

enum class StreetProp { Truck, Cargo, Canopy, Garage, Turbine, Containers, Count };

struct ShowcaseAssets {
    std::array<std::vector<ScenePiece>,static_cast<std::size_t>(StreetProp::Count)> props;
    lam::three::Material road, pavement, panel, wall, poster;
};

ShowcaseAssets load_showcase(lam::three::Renderer &renderer);

} // namespace echo
