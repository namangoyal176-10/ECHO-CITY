#include "raven.h"

#include <algorithm>
#include <cmath>

namespace echo {
namespace {
using namespace lam::three;

constexpr Rgb shell{48,62,78}, plating{79,98,116}, joint{29,41,51};
constexpr Rgb visor{83, 240, 255}, cyan{56, 197, 219};

struct Piece {
    Material material;
    bool bevel;
};

constexpr auto kit = [] {
    std::array<Piece, 32> pieces{};
    const Piece dark{{shell}, true}, plate{{plating}, true}, rubber{{joint}, true};
    const Piece light{{cyan, {}, .86f}, false}, glass{{visor, {}, 1}, false};
    pieces = {dark, plate, light, dark, plate, glass, plate, dark, light, light,
              plate, dark, plate, rubber, light, rubber, plate, rubber, plate, light, rubber,
              plate, dark, plate, rubber, light, rubber, plate, rubber, plate, light, rubber};
    return pieces;
}();

} // namespace

void Raven::create(lam::World &world, const Art &art) {
    for (std::size_t i = 0; i < armor_.size(); ++i) {
        armor_[i] = world.create();
        world.add<Transform3D>(armor_[i]);
        const MeshId mesh=i==4 ? art.helmet:kit[i].bevel ? art.armor:art.box;
        world.add<MeshInstance>(armor_[i], MeshInstance{mesh,kit[i].material});
    }
    if (art.shadow.value) {
        shadow_ = world.create();
        world.add<Transform3D>(shadow_);
        world.add<MeshInstance>(shadow_, MeshInstance{art.plane, {{255,255,255},art.shadow,1}, true,true,true});
    }
}

void Raven::pose(lam::World &world,const RavenPose &frame) const {
    const auto &[feet,yaw,height,body,state,time,visible,ground]=frame;
    const float pace = std::hypot(body.velocity.x, body.velocity.z);
    const float run_blend=std::clamp((pace-3.8f)/2.8f,0.f,1.f);
    const float amplitude=std::clamp(pace/3.0f,0.f,1.f)*std::lerp(.41f,.66f,run_blend);
    const float wave = std::sin(state.stride) * amplitude;
    const float breathing = .012f * std::sin(static_cast<float>(time) * 3.3f);
    const float bend = body.crouched ? -.29f : std::lerp(-.04f,-.16f,run_blend);
    const float landing = body.grounded ? state.landing * .10f : 0;
    const Vec3 orientation{0,yaw,0};
    std::size_t cursor = 0;
    auto part = [&](Vec3 offset, Vec3 size, float angle = 0) {
        const auto id = armor_[cursor++];
        world.get<Transform3D>(id) = {feet + rotate(offset, orientation), {angle,yaw,0}, size};
        world.get<MeshInstance>(id).visible = visible;
    };
    const float chest = height * .665f + breathing - landing;
    const float helmet = height * .878f + breathing - landing;
    const float hip = height * .455f - landing;
    const float plate_height = height * .22f;
    part({0,chest,0}, {.413f,plate_height,.31f}, bend);
    part({0,chest+.027f,-.133f}, {.36f,plate_height*.80f,.105f}, bend);
    part({0,chest+.070f,-.196f}, {.20f,.032f,.028f}, bend);
    part({0,hip,0}, {.35f,.19f,.27f}, bend);
    part({0,helmet,0}, {.305f,height*.206f,.313f}, bend*.4f);
    part({0,helmet+.034f,-.144f}, {.232f,.051f,.051f}, bend*.4f);
    part({0,helmet-.078f,-.120f}, {.254f,.091f,.092f}, bend*.4f);
    part({0,chest-.028f,.22f}, {.38f,plate_height,.195f}, bend);
    part({-.104f,chest-.020f,.324f}, {.028f,plate_height*.58f,.023f}, bend);
    part({ .104f,chest-.020f,.324f}, {.028f,plate_height*.58f,.023f}, bend);

    for (float side : {-1.f, 1.f}) {
        const float arm = body.grounded ? wave * side + (body.crouched ? -.19f:0.f) : -.45f + side*.11f;
        const float forearm = arm - (body.crouched ? .53f : .25f);
        const Vec3 shoulder{side*.267f,chest+.108f,.012f};
        const float upper_arm = height*.145f, lower_arm = height*.145f;
        const auto under = [](float length, float angle) { return rotate({0,-length,0},{angle,0,0}); };
        const Vec3 elbow = shoulder + under(upper_arm,arm);
        part(shoulder, {.171f,.121f,.224f}, arm);
        part(shoulder + under(upper_arm*.55f,arm), {.124f,upper_arm,.123f}, arm);
        part(elbow + under(lower_arm*.44f,forearm), {.143f,lower_arm,.139f}, forearm);
        part(elbow + under(lower_arm,forearm), {.090f,.105f,.082f}, forearm);
        part(elbow + under(lower_arm*.50f,forearm) + Vec3{side*.066f,0,0}, {.024f,.081f,.064f}, forearm);

        const float thigh = body.grounded ? -wave*side + (body.crouched ? -.58f : 0.f) : -.74f+side*.20f;
        const float shin = body.grounded ? thigh*.39f + (body.crouched ? .72f : .11f) : .53f;
        const float leg = height*.217f;
        const Vec3 pelvis{side*.109f,hip,0};
        const Vec3 knee = pelvis + under(leg,thigh);
        Vec3 ankle = knee + under(leg*.87f,shin);
        if (body.grounded) ankle.y = std::max(.098f, ankle.y);
        part(pelvis, {.18f,.15f,.185f}, thigh);
        part(pelvis + under(leg*.51f,thigh), {.166f,leg,.177f}, thigh);
        part(knee, {.162f,.138f,.174f}, shin);
        part(knee + under(leg*.45f,shin), {.148f,leg*.85f,.150f}, shin);
        part(ankle + Vec3{0,.026f,-.059f}, {.144f,.103f,.243f}, body.grounded ? 0.f : shin*.35f);
        part(ankle + Vec3{0,.053f,-.172f}, {.104f,.034f,.030f});
    }
    if (shadow_) {
        world.get<Transform3D>(shadow_) = {{feet.x,ground+.052f,feet.z}, {}, {1.16f,1,.95f}};
        world.get<MeshInstance>(shadow_).visible = feet.y-ground < 1.8f;
    }
}

} // namespace echo
