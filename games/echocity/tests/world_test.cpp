#include "audio_model.h"
#include "city.h"
#include "gameplay.h"

#include <cmath>

#include <doctest/doctest.h>
#include <lam/core/app.h>

namespace {
using namespace echo;
using namespace lam::three;

struct Fixture {
    lam::App app;
    Renderer renderer;
    City city;
    Fixture() {
        app.register_component<Transform3D>().register_component<MeshInstance>();
        city=build_city(app.main_world(),make_art(renderer,false));
    }
};

bool walk(CharacterBody &body,Vec3 target,std::span<const Bounds> solids) {
    constexpr CharacterSettings settings{.step_height=.31f};
    for (int i=0;i<1800;++i) {
        const Vec3 next=target-body.feet;
        if (std::hypot(next.x,next.z)<.14f && std::abs(next.y)<.14f && body.grounded) return true;
        const Vec3 direction=normalized({next.x,0,next.z});
        step_character(body,settings,{.right=direction.x,.forward=-direction.z},0,1.f/60,solids);
    }
    MESSAGE("Route stalled at ",body.feet.x,", ",body.feet.y,", ",body.feet.z);
    return false;
}

TEST_CASE("district grid retains boundary walls without duplicating spanning colliders") {
    Fixture world;
    CHECK(surface_area==4.f*step1d_area);
    CHECK(world.city.vehicles>=7);
    CHECK(world.city.doors.size()==3);
    CollisionGrid::Query cache;
    const auto clipped=world.city.collision.query({80,0,-40},4,cache);
    REQUIRE(clipped.size()<world.city.solids.size()/3);
    CharacterBody walker{{80,0,-40}};
    for (int i=0;i<120;++i) step_character(walker,{}, {.right=1},0,1.f/60,clipped);
    CHECK(walker.feet.x==doctest::Approx(district_limits.max.x-.32f));
    CHECK(walker.grounded);
}

TEST_CASE("metro descent, tunnel and staircase exit are physically traversable") {
    Fixture world;
    auto solid=world.city.solids;
    for (auto &door:world.city.doors) {
        door.motion.open=true;
        door.motion.opening=1;
        CHECK(door.motion.collider().min.y==door.motion.collider().max.y);
    }
    CharacterBody body{{18,-.01f,42}};
    REQUIRE(walk(body,{18,-4,58},solid));
    REQUIRE(walk(body,{18,-4,65.1f},solid));
    REQUIRE(walk(body,{43,-4,65.1f},solid));
    CHECK(audio_zone(body.feet)==Zone::Metro);
    CHECK(surface_at(body.feet)==Surface::Metal);
    REQUIRE(walk(body,{18,-4,65.1f},solid));
    REQUIRE(walk(body,{18,-.01f,42},solid));
}

TEST_CASE("Skydeck stairs and Glass Exchange secret connect to street-level geometry") {
    Fixture world;
    CharacterBody rooftop{{53.7f,-.01f,-6}};
    REQUIRE(walk(rooftop,{53.7f,5.04f,12},world.city.solids));
    CHECK(audio_zone(rooftop.feet)==Zone::Rooftop);
    CharacterBody skydeck_ramp{{60.25f,-.01f,47}};
    REQUIRE(walk(skydeck_ramp,{60.25f,5.04f,22},world.city.solids));
    CharacterBody ramp{{71,-.01f,-9}};
    REQUIRE(walk(ramp,{71,1.2f,-2},world.city.solids));
    CharacterBody exchange{{-73.45f,-.01f,-4}};
    REQUIRE(walk(exchange,{-73.45f,4.20f,10},world.city.solids));
    CHECK(location_name(exchange.feet)=="Exchange Roof");
    Exploration survey;
    CHECK(survey.visit(rooftop.feet));
    CHECK(survey.checkpoint_index==5);
    CharacterBody inside{{-60.9f,-.01f,6.1f}};
    REQUIRE(walk(inside,{-60.9f,.025f,13},world.city.solids));
    REQUIRE(walk(inside,{-70,.025f,13},world.city.solids));
    REQUIRE(walk(inside,{-70,.025f,18},world.city.solids));
    CHECK(survey.visit(inside.feet));
    CHECK(survey.known(6));
    CHECK(survey.checkpoint_index==5);
}

TEST_CASE("exploration updates checkpoints and a door refuses to close on Raven") {
    Exploration survey;
    CHECK(survey.visit(checkpoint));
    CHECK_FALSE(survey.visit(checkpoint));
    for (std::size_t i=1;i<5;++i) CHECK(survey.visit(landmarks[i].location));
    CHECK(survey.complete());
    CHECK(survey.checkpoint_index==4);
    OperatorState operator_state;
    CharacterBody falling{{100,-13,10}};
    auto recovery=update_operator(operator_state,falling,{}, {},0,1.f/60,{},survey.respawn());
    CHECK(recovery.respawned);
    CHECK(falling.feet.z==landmarks[4].respawn.z);

    Door door{{{-1,0,-.1f},{1,2.3f,.1f}},1,true};
    CHECK_FALSE(door.toggle({6,0,0}));
    REQUIRE(door.toggle({0,0,0}));
    door.step(1,{0,0,0});
    CHECK(door.open);
    CHECK(door.opening==1);
}

TEST_CASE("stereo attenuation, volume controls and environmental crossfade are bounded") {
    const Stereo right=spatial_gain({7,0,0},{},0,32);
    const Stereo left=spatial_gain({-7,0,0},{},0,32);
    CHECK(right.right>right.left);
    CHECK(left.left>left.right);
    CHECK(right.right==doctest::Approx(left.left));
    CHECK(spatial_gain({25,0,0},{},0,32).right<right.right);
    CHECK(spatial_gain({32,0,0},{},0,32).right==0);
    AudioSettings settings;
    const float original_master=settings.master;
    settings.adjust(AudioBus::Music,3);
    settings.adjust(AudioBus::Effects,-3);
    CHECK(settings.music==1);
    CHECK(settings.effects==0);
    CHECK(settings.master==original_master);
    ZoneBlend rooms;
    rooms.step(Zone::Metro,.1f);
    CHECK(rooms.weights[0]>rooms.weights[1]);
    rooms.step(Zone::Metro,5.f);
    CHECK(rooms.weights[1]>.99f);
    CHECK(rooms.weights[0]+rooms.weights[1]==doctest::Approx(1.f));
    CHECK(compass(0)=="N");
}
}
