#include <lam/three/scene.h>

#include <array>
#include <cmath>
#include <numbers>

#include <doctest/doctest.h>

namespace {
using namespace lam::three;

constexpr Bounds floor{{-100, -2, -100}, {100, 0, 100}};
constexpr float tick = 1.0f / 60.0f;
constexpr CharacterSettings settings;

Vec3 cross(Vec3 a, Vec3 b) {
    return {a.y * b.z - a.z * b.y, a.z * b.x - a.x * b.z, a.x * b.y - a.y * b.x};
}

TEST_CASE("unit mesh has outward winding, unit normals and bounded UVs") {
    const auto mesh = unit_box();
    REQUIRE(mesh.size() == 36);
    for (std::size_t i = 0; i < mesh.size(); i += 3) {
        const auto &a = mesh[i];
        const auto &b = mesh[i + 1];
        const auto &c = mesh[i + 2];
        CHECK(dot(cross(b.position - a.position, c.position - a.position), a.normal) ==
              doctest::Approx(1));
    }
    for (const auto &v : mesh) {
        CHECK(dot(v.normal, v.normal) == doctest::Approx(1));
        CHECK(dot(v.position, v.normal) == doctest::Approx(0.5));
        CHECK(v.u >= 0);
        CHECK(v.u <= 1);
        CHECK(v.v >= 0);
        CHECK(v.v <= 1);
    }
}

TEST_CASE("gravity lands the player and a jump gains height then lands") {
    CharacterBody body{{0, 6, 0}};
    const std::array solids{floor};
    for (int i = 0; i < 90; ++i) step_character(body, settings, {}, 0, tick, solids);
    REQUIRE(body.grounded);
    CHECK(body.feet.y == doctest::Approx(0));
    step_character(body, settings, {.jump = true}, 0, tick, solids);
    CHECK_FALSE(body.grounded);
    CHECK(body.feet.y > 0);
    const float takeoff = body.velocity.y;
    step_character(body, settings, {.jump = true}, 0, tick, solids);
    CHECK(body.velocity.y < takeoff);
    for (int i = 0; i < 90; ++i) step_character(body, settings, {}, 0, tick, solids);
    CHECK(body.grounded);
    CHECK(body.feet.y == doctest::Approx(0));
}

TEST_CASE("swept character cannot tunnel through a thin obstacle and slides along it") {
    const std::array solids{floor, Bounds{{1, 0, -100}, {1.01f, 5, 100}}};
    CharacterBody body{};
    step_character(body, settings, {.right = 1, .forward = 1, .sprint = true}, 0, 1, solids);
    CHECK(body.feet.x == doctest::Approx(1.0f - settings.radius));
    CHECK(body.feet.z < -4);
    CHECK(body.grounded);
}

TEST_CASE("crouch fits under a ceiling and cannot stand until clear") {
    const std::array solids{floor, Bounds{{-2, 1.30f, -2}, {2, 2, 2}}};
    CharacterBody body{{0, 0, 0}, {}, true, true};
    step_character(body, settings, {.jump = true}, 0, tick, solids);
    CHECK(body.crouched);
    CHECK(body.feet.y == doctest::Approx(0));
    body.feet.x = 3;
    step_character(body, settings, {}, 0, tick, solids);
    CHECK_FALSE(body.crouched);
}

TEST_CASE("movement responds to yaw, clamps diagonals, and uses elapsed time") {
    const std::array solids{floor};
    CharacterBody fine{}, coarse{}, diagonal{}, sprinting{};
    for (int i = 0; i < 60; ++i) step_character(fine, settings, {.forward = 1}, 0, tick, solids);
    for (int i = 0; i < 30; ++i) step_character(coarse, settings, {.forward = 1}, 0, 2 * tick, solids);
    step_character(diagonal, settings, {.right = 1, .forward = 1}, 0, 1, solids);
    step_character(sprinting, settings, {.forward = 1, .sprint = true}, -std::numbers::pi_v<float> / 2, 1,
                   solids);
    CHECK(fine.feet.z == doctest::Approx(coarse.feet.z));
    CHECK(dot(diagonal.feet, diagonal.feet) == doctest::Approx(settings.walk_speed * settings.walk_speed));
    CHECK(sprinting.feet.x == doctest::Approx(settings.sprint_speed));
}

TEST_CASE("camera projects forward, clamps vertical look, and avoids the wall behind it") {
    const Vec3 eye{0, 1.6f, 0};
    const std::array solids{Bounds{{-3, -1, 1.8f}, {3, 4, 2.2f}}};
    CameraRig rig{ViewMode::FirstPerson, 0, 0};
    const auto first = camera_view(rig, eye, solids);
    CHECK(first.eye.z == 0);
    CHECK(first.target.z == doctest::Approx(-1));
    rig.mode = ViewMode::ThirdPerson;
    const auto clear = camera_view(rig, eye, {});
    const auto obstructed = camera_view(rig, eye, solids);
    CHECK(clear.eye.z > 4.0f);
    CHECK(obstructed.eye.z > 0);
    CHECK(obstructed.eye.z < 1.8f);
    rig.look(100.0f, 100.0f);
    CHECK(std::abs(rig.yaw) <= std::numbers::pi_v<float>);
    CHECK(rig.pitch == doctest::Approx(1.4f));
}
}
