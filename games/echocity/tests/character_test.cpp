#include "raven.h"
#include "save_writer.h"

#include <doctest/doctest.h>
#include <lam/core/app.h>
#include <cmath>

namespace {
using namespace echo;
using namespace lam::three;

float highest(std::span<const Vertex> vertices) {
    float result=-10;
    for (const auto &v:vertices) {
        CHECK(std::isfinite(v.position.y));
        result=std::max(result,v.position.y);
    }
    return result;
}

TEST_CASE("Raven loads the packaged skinned GLB and samples its bind and motion data") {
    const auto asset=load_skinned_glb(raven_glb());
    REQUIRE(asset);
    CHECK(asset->joints.size()==17);
    CHECK(asset->surfaces.size()==7);
    CHECK(asset->clips.size()==35);
    CHECK_FALSE(load_skinned_glb(raven_glb().first(40)));
    CHECK_FALSE(load_skinned_glb({}));
    CHECK(asset->joints[0].name=="pelvis");
    CHECK(asset->joints[1].parent==0);

    std::array<Matrix,max_character_joints> skin{};
    skin_character(*asset,asset->bind_pose,skin);
    const auto &surface=asset->surfaces[1];
    std::vector<Vertex> indexed(surface.vertices.size()),triangles(surface.indices.size());
    deform_surface(surface,skin,indexed,triangles);
    for (std::size_t i=0;i<indexed.size();++i) {
        CHECK(indexed[i].position.x==doctest::Approx(surface.vertices[i].bind.position.x));
        CHECK(indexed[i].position.y==doctest::Approx(surface.vertices[i].bind.position.y));
        CHECK(indexed[i].position.z==doctest::Approx(surface.vertices[i].bind.position.z));
    }

    const auto crouch=std::ranges::find(asset->clips,std::string_view("crouch"),&AnimationClip::name);
    REQUIRE(crouch!=asset->clips.end());
    SkeletonPose pose;
    sample_clip(*asset,static_cast<std::size_t>(crouch-asset->clips.begin()),.4f,pose);
    skin_character(*asset,pose,skin);
    deform_surface(surface,skin,indexed,triangles);
    CHECK(highest(indexed)<1.80f);
    CHECK(indexed.front().position.y!=doctest::Approx(surface.vertices.front().bind.position.y));
}

TEST_CASE("Directional locomotion and upper body gestures blend through real clips") {
    const auto asset=load_skinned_glb(raven_glb());
    REQUIRE(asset);
    CharacterAnimator animator;
    REQUIRE(animator.bind(*asset));
    LocomotionPose motion{.grounded=true};
    const auto start=animator.advance(*asset,motion,0,0);
    motion.local_velocity={0,0,-2.f};
    const auto blended=animator.advance(*asset,motion,1.5f,.016f);
    CHECK(animator.locomotion()==SuitClip::Walk);
    CHECK(std::abs(blended[0].translation.y-start[0].translation.y)<.015f);
    const auto walking=animator.advance(*asset,motion,1.5f,.18f);
    animator.signal(SuitClip::Door);
    const auto use=animator.advance(*asset,motion,1.5f,.25f*.66f);
    CHECK(animator.active_gesture()==SuitClip::Door);
    CHECK(use[0].translation.y==doctest::Approx(walking[0].translation.y));
    CHECK(std::abs(use[11].rotation.x-walking[11].rotation.x)>.04f);
    animator.signal(SuitClip::Defeat);
    animator.signal(SuitClip::Pickup);
    CHECK(animator.active_gesture()==SuitClip::Defeat);
    animator.signal(SuitClip::Recover);
    CHECK(animator.active_gesture()==SuitClip::Recover);
    CHECK(locomotion_clip({{0,0,2},true})==SuitClip::Backward);
    CHECK(locomotion_clip({{-2,0,0},true})==SuitClip::Left);
    CHECK(locomotion_clip({{2,0,0},true})==SuitClip::Right);
    CHECK(locomotion_clip({{0,0,-4},true})==SuitClip::Run);
    CHECK(locomotion_clip({{0,0,-6},true,false,true})==SuitClip::Sprint);
    CHECK(locomotion_clip({{},true,true})==SuitClip::Crouch);
    CHECK(locomotion_clip({{1,0,0},true,true})==SuitClip::CrouchWalk);
    CHECK(locomotion_clip({{},false})==SuitClip::Jump);
    CHECK(locomotion_clip({{},true,false,false,2})==SuitClip::Turn);
}

TEST_CASE("Raven faces the view when backpedalling and turns toward lateral travel") {
    CHECK(character_heading(0,0,{0,0,4},.1f)==doctest::Approx(0));
    const float face=character_heading(0,0,{4,0,0},.1f);
    CHECK(face<-.15f);
    CHECK(face>-.6f);
    CHECK(std::abs(character_heading(0,2,{0,0,0},.016f))<.1f);
}

TEST_CASE("Character settings round-trip and reject invalid options") {
    const CharacterStyle style{2,1,1};
    REQUIRE(parse_character_style(serialize_character_style(style)));
    CHECK(*parse_character_style(serialize_character_style(style))==style);
    CHECK_FALSE(parse_character_style("ECHO_RAVEN_1 3 0 0"));
    CHECK_FALSE(parse_character_style("ECHO_RAVEN_1 0 0 2"));
    CHECK_FALSE(parse_character_style("ECHO_RAVEN_1 0 0 0 extra"));
    CHECK(characters[0].id==CharacterId::Raven);
    CHECK(characters[1].asset.empty());
}

TEST_CASE("Raven renderer resources have an explicit lifetime and can be reloaded") {
    lam::App app;
    app.register_component<Transform3D>().register_component<MeshInstance>();
    auto &world=app.main_world();
    Renderer renderer;
    Art no_graphics{};
    Raven raven;
    REQUIRE(raven.create(world,renderer,no_graphics));
    std::vector<lam::Entity> added;
    for (auto [entity, mesh]:world.view<MeshInstance>()) {
        CHECK(mesh.mesh.value>0);
        added.push_back(entity);
    }
    CHECK(added.size()==7);
    raven.preview(world,renderer,.17f,1.f/60);
    raven.release(world,renderer);
    CHECK_FALSE(raven.ready());
    for (const auto entity:added) CHECK_FALSE(world.alive(entity));
    REQUIRE(raven.create(world,renderer,no_graphics));
    raven.release(world,renderer);
}
}
