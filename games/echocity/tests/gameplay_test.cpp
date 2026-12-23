#include "gameplay.h"
#include "hud_layout.h"

#include <array>
#include <cmath>

#include <doctest/doctest.h>

namespace {
using namespace echo;
using namespace lam::three;

constexpr std::array flat{Bounds{{-100, -2, -100}, {100, 0, 100}}};
constexpr float tick = 1.f/60.f;
constexpr CharacterSettings settings{.gravity = 22, .jump_speed = 7.8f, .acceleration = 25, .braking = 31};

TEST_CASE("Desktop mission captions keep clear of both HUD side columns") {
    for (int viewport:{640,760,900,1280,1920}) {
        const auto lane=desktop_center_lane(viewport);
        CHECK(lane.left>=262);
        CHECK(lane.left+lane.width<=viewport-168);
        CHECK(lane.width>=164);
    }
}

TEST_CASE("A camera beside a doorway can retreat from contact padding") {
    const std::array jamb{Bounds{{.07f,0.f,-.26f},{.45f,3.f,.26f}}};
    CameraRig rig{.yaw=1.5707963f,.adaptive_shoulder=false};
    CameraFollow follow;
    const auto into=follow_camera(rig,{},1.6f,jamb,follow,.016f);
    CHECK(into.eye.x<.08f);
    rig.yaw=-1.5707963f;
    follow={};
    const auto away=follow_camera(rig,{},1.6f,jamb,follow,.016f);
    CHECK(away.eye.x< -3.f);
}

TEST_CASE("movement accelerates and brakes while the wall sweep stays solid") {
    constexpr std::array solids{flat[0], Bounds{{-2,0,-2},{2,4,-1.90f}}};
    CharacterBody body{};
    OperatorState state;
    update_operator(state,body,settings,{.forward = 1},0,tick,solids);
    CHECK(-body.velocity.z == doctest::Approx(settings.acceleration*tick));
    for (int i = 0; i < 120; ++i) update_operator(state,body,settings,{.forward = 1},0,tick,solids);
    CHECK(body.feet.z == doctest::Approx(-1.90f + settings.radius));
    CHECK(body.velocity.z == doctest::Approx(0));
    for (int i = 0; i < 10; ++i) update_operator(state,body,settings,{.forward = -1},0,tick,solids);
    const float speed = body.velocity.z;
    update_operator(state,body,settings,{},0,tick,solids);
    CHECK(body.velocity.z > 0);
    CHECK(body.velocity.z < speed);
}

TEST_CASE("sprint consumes suit energy and exhaustion prevents another sprint until recovery") {
    CharacterBody body{{0,0,0},{},true};
    OperatorState state;
    state.energy = 2;
    for (int i = 0; i < 10; ++i)
        update_operator(state,body,settings,{.forward = 1,.sprint = true},0,tick,flat);
    REQUIRE(state.exhausted);
    CHECK(state.energy == 0);
    CHECK_FALSE(state.sprinting);
    for (int i = 0; i < 50; ++i) update_operator(state,body,settings,{},0,tick,flat);
    CHECK(state.energy > 0);
    CHECK(state.exhausted);
    for (int i = 0; i < 150; ++i) update_operator(state,body,settings,{},0,tick,flat);
    CHECK(state.energy >= 25);
    CHECK_FALSE(state.exhausted);
}

TEST_CASE("jump buffering persists through touchdown and generates one takeoff event") {
    CharacterBody body{{0,.09f,0},{0,-2.5f,0}};
    OperatorState state;
    int takes = 0;
    for (int i = 0; i < 8; ++i) {
        const auto event = update_operator(state,body,settings,{.jump = i == 0},0,tick,flat);
        takes += event.jumped;
    }
    CHECK(takes == 1);
    CHECK(body.feet.y > .4f);
    CHECK(state.jump_buffer == 0);
}

TEST_CASE("hard falls deplete health and the checkpoint restores a defeated operator") {
    CharacterBody body{{0,5,0}};
    OperatorState state;
    MovementEvents events;
    for (int i = 0; i < 100 && !events.landed; ++i)
        events = update_operator(state,body,settings,{},0,tick,flat);
    REQUIRE(events.landed);
    CHECK(events.impact > 8.8f);
    CHECK(state.health < 100);
    CHECK(state.health > 0);
    body = {{0,20,0}};
    state.health = 1;
    for (int i = 0; i < 130 && !events.respawned; ++i)
        events = update_operator(state,body,settings,{},0,tick,flat);
    REQUIRE(events.respawned);
    CHECK(body.feet.z == checkpoint.z);
    CHECK(state.health == 100);
    CHECK(state.energy == 100);
}

TEST_CASE("third-person boom snaps inward at obstructions and extends gradually") {
    CameraRig rig{.pitch = 0};
    CameraFollow follow;
    const std::array wall{Bounds{{-3,-1,1.8f},{3,4,2.2f}}};
    const Vec3 feet{};
    const auto clear = follow_camera(rig,feet,1.6f,{},follow,tick);
    REQUIRE(clear.eye.z > 4.f);
    const auto blocked = follow_camera(rig,feet,1.6f,wall,follow,tick);
    CHECK(blocked.eye.z < 1.8f);
    const auto easing = follow_camera(rig,feet,1.6f,{},follow,tick);
    CHECK(easing.eye.z > blocked.eye.z);
    CHECK(easing.eye.z < clear.eye.z);
    rig.mode = ViewMode::FirstPerson;
    const auto first = follow_camera(rig,feet,1.6f,wall,follow,tick);
    CHECK(first.eye.z == 0);
    CHECK(first.target.z == doctest::Approx(-1));
    CHECK_FALSE(follow.initialized);
}
}

TEST_CASE("Camera-relative motion follows all four axes, with bounded diagonal and analog speed") {
    using namespace echo;
    using namespace lam::three;
    constexpr float half_pi=1.5707963268f;
    constexpr std::array<Vec3,4> forward{{{0,0,-1},{-1,0,0},{0,0,1},{1,0,0}}};
    constexpr std::array<Vec3,4> right{{{1,0,0},{0,0,-1},{-1,0,0},{0,0,1}}};
    const std::array<Bounds,1> movement_floor{{{{-50,-1,-50},{50,0,50}}}};
    const CharacterSettings steering{.acceleration=25.f,.braking=31.f,.step_height=.31f};
    for (std::size_t i=0;i<4;++i) {
        const auto yaw=half_pi*static_cast<float>(i);
        CharacterBody walk,diagonal,analog;
        for (int k=0;k<100;++k) {
            step_character(walk,steering,{.forward=1},yaw,1.f/60.f,movement_floor);
            step_character(diagonal,steering,{.right=1,.forward=1},yaw,1.f/60.f,movement_floor);
            step_character(analog,steering,{.forward=.5f},yaw,1.f/60.f,movement_floor);
        }
        CHECK(dot(walk.velocity,forward[i])==doctest::Approx(steering.walk_speed));
        CHECK(dot(walk.velocity,right[i])==doctest::Approx(0).epsilon(.0001));
        CHECK(dot(diagonal.velocity,forward[i])==doctest::Approx(steering.walk_speed*.7071068f));
        CHECK(dot(diagonal.velocity,right[i])==doctest::Approx(steering.walk_speed*.7071068f));
        CHECK(dot(analog.velocity,forward[i])==doctest::Approx(steering.walk_speed*.5f));
    }
}

TEST_CASE("Turning the camera while jumping keeps the player airborne and the camera out of walls") {
    using namespace echo;
    using namespace lam::three;
    const std::array<Bounds,1> movement_floor{{{{-20,-1,-20},{20,0,20}}}};
    CharacterBody body{.grounded=true};
    OperatorState op;
    CameraRig rig;
    bool jumped=false,landed=false;
    float peak=0;
    for (int i=0;i<90;++i) {
        if (i<45) rig.look(.032f,.004f);
        const auto event=update_operator(op,body,{.acceleration=25.f,.braking=31.f},{.forward=1,.jump=i==0},
                                         rig.yaw,1.f/60.f,movement_floor);
        jumped|=event.jumped;
        landed|=event.landed;
        peak=std::max(peak,body.feet.y);
    }
    CHECK(jumped);
    CHECK(landed);
    CHECK(peak>1.f);
    CHECK(body.feet.x<-1.f);
    CHECK(body.feet.y==0);
    CHECK(movement_facing(0,{-1,0,0},1.f/60.f)>0);
    CameraFollow follow;
    const std::array<Bounds,1> wall{{{{-2,0,1},{2,3,1.4f}}}};
    const auto view=follow_camera({}, {},1.6f,wall,follow,1.f/60.f);
    CHECK(view.eye.z<1.f);
    CHECK(follow.fraction<1);
}

TEST_CASE("adaptive third-person shoulder clears a nearby side obstacle and preserves first person") {
    const std::array<Bounds,1> wall{{{{.21f,1.27f,.68f},{1.1f,3.4f,5}}}};
    const Vec3 feet{};
    CameraRig rig{.pitch=0};
    CameraFollow original;
    const auto clipped=follow_camera(rig,feet,1.55f,wall,original,1.f/60);
    rig.adaptive_shoulder=true;
    CameraFollow adaptive;
    const auto clear=follow_camera(rig,feet,1.55f,wall,adaptive,1.f/60);
    CHECK(clear.eye.z>clipped.eye.z+.5f);
    CHECK(clear.eye.x<=.05f);
    rig.mode=ViewMode::FirstPerson;
    const auto first=follow_camera(rig,feet,1.55f,wall,adaptive,1.f/60);
    CHECK(first.eye.y==doctest::Approx(1.55f));
    CHECK(first.eye.z==0);
}
