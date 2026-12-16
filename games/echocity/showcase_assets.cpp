#include "showcase_assets.h"

#include <algorithm>
#include <array>
#include <string>

namespace echo {
namespace {
using namespace lam::three;
struct Blob { std::string_view name; std::span<const unsigned char> bytes; };
#include "echocity_showcase_data.inc"

TextureId tile(Renderer &renderer,std::string_view name) {
    return renderer.load_texture(name,".jpg",visual_blob(name));
}

lam::three::Material surface(Renderer &renderer,std::string_view name,Rgb tint,float metallic,float roughness) {
    const std::string base(name);
    return {.tint=tint,.texture=tile(renderer,base+"_Diffuse.jpg"),.uv_repeat=1.f,.sheen=metallic*.22f,
            .normal=tile(renderer,base+"_nor_gl.jpg"),.orm=tile(renderer,base+"_arm.jpg"),
            .metallic=metallic,.roughness=roughness};
}
}

std::span<const unsigned char> visual_blob(std::string_view name) {
    const auto match=std::ranges::find(showcase_blobs,name,&Blob::name);
    return match==showcase_blobs.end() ? std::span<const unsigned char>{}:match->bytes;
}

ShowcaseAssets load_showcase(Renderer &renderer) {
    ShowcaseAssets bank;
    bank.road=surface(renderer,"asphalt_floor",{175,190,214},.30f,.33f);
    bank.pavement=surface(renderer,"worn_concrete_floor",{168,185,189},.05f,.77f);
    bank.panel=surface(renderer,"metal_plate",{137,166,177},.66f,.35f);
    bank.wall=surface(renderer,"plastered_wall",{170,179,183},.01f,.86f);
    bank.poster={{255,239,210},tile(renderer,"meridian.jpg"),1.f};
    constexpr std::array names{"spacetruck.glb","cargo_A_packed.glb","structure_low.glb",
                               "basemodule_garage.glb","windturbine_low.glb","containers_C.glb"};
    for (std::size_t i=0;i<names.size();++i) {
        const auto asset=load_static_glb(visual_blob(names[i]));
        if (!asset) continue;
        // The KayKit props share one color atlas.
        const auto textures=cache_images(renderer,"showcase/kay-atlas",asset->images);
        auto &model=bank.props[i];
        model.reserve(asset->surfaces.size());
        for (const auto &part:asset->surfaces)
            model.push_back({renderer.add_mesh(part.vertices),bind_images(part.material,part.maps,textures)});
    }
    return bank;
}

} // namespace echo
