#include "gameplay.h"

#include <array>
#include <cmath>

#include <doctest/doctest.h>

namespace {
using namespace echo;
using namespace lam::three;

constexpr std::array flat{Bounds{{-100, -2, -100}, {100, 0, 100}}};
constexpr float tick = 1.f/60.f;
constexpr CharacterSettings settings{.gravity = 22, .jump_speed = 7.8f, .acceleration = 25, .braking = 31};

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
