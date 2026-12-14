#include "city.h"

#include <algorithm>
#include <array>
#include <cmath>
#include <cstdio>
#include <utility>

#include <lam/core/app.h>
#include <lam/core/platform.h>
#include <lam/core/raylib_platform.h>
#include <raylib.h>

namespace echo {
namespace {
using namespace lam::three;

struct Player {
    CharacterBody body{{0, 0, 10}};
    Vec3 previous = body.feet;
};

struct AvatarPart {
    Vec3 offset;
    Vec3 scale;
    Rgb color;
    float emission = 0;
};

constexpr std::array avatar_parts{
    AvatarPart{{0, 0.63f, 0}, {0.49f, 0.38f, 0.34f}, {77, 114, 151}},
    AvatarPart{{0, 0.90f, 0}, {0.35f, 0.20f, 0.31f}, {114, 140, 179}},
    AvatarPart{{0, 0.90f,-0.16f}, {0.30f, 0.055f, 0.035f}, {83, 244, 255}, 1.0f},
    AvatarPart{{-0.30f, 0.62f, 0}, {0.13f, 0.37f, 0.19f}, {65, 91, 126}},
    AvatarPart{{ 0.30f, 0.62f, 0}, {0.13f, 0.37f, 0.19f}, {65, 91, 126}},
    AvatarPart{{-0.14f, 0.23f, 0}, {0.19f, 0.46f, 0.23f}, {57, 79, 113}},
    AvatarPart{{ 0.14f, 0.23f, 0}, {0.19f, 0.46f, 0.23f}, {57, 79, 113}},
};

struct Session {
    Renderer renderer;
    City city;
    CharacterSettings movement;
    CharacterInput input;
    CameraRig camera;
    PerspectiveView view;
    RenderStats stats;
    lam::Entity player;
    std::array<lam::Entity, avatar_parts.size()> avatar;
    bool capturing = false;
    bool debug = false;
    bool smoke = false;
    bool stopped_at_barrier = false;
    bool jumped = false;
    bool crouched = false;
    bool first_person = false;
    bool third_person = false;
};

void setup(lam::Ctx &ctx) {
    auto &session = ctx.res<Session>();
    session.smoke = ctx.app().options().has("--smoke");
    auto &world = ctx.world();
    const auto vertices = unit_box();
    const auto mesh = session.renderer.add_mesh(vertices);
    session.city = build_city(world, session.renderer, mesh);
    session.player = world.create();
    world.add<Player>(session.player);
    for (std::size_t i = 0; i < avatar_parts.size(); ++i) {
        const auto &part = avatar_parts[i];
        const auto entity = world.create();
        session.avatar[i] = entity;
        world.add<Transform3D>(entity);
        world.add<MeshInstance>(entity, MeshInstance{mesh, {part.color, {}, part.emission}});
    }
}

void desktop_input(lam::Ctx &ctx) {
    auto &app = ctx.app();
    auto &session = ctx.res<Session>();
    if (!app.platform().has_gpu() || app.options().hidden || session.smoke) return;

    const bool focused = IsWindowFocused();
    if (!focused && session.capturing) app.set_paused(true);
    if (focused && IsKeyPressed(KEY_ESCAPE)) app.set_paused(!app.paused());
    if (focused && app.paused() && IsMouseButtonPressed(MOUSE_BUTTON_LEFT)) app.set_paused(false);

    const bool capture = focused && !app.paused();
    const bool changed_capture = capture != session.capturing;
    if (changed_capture) {
        session.capturing = capture;
        if (capture) DisableCursor();
        else EnableCursor();
    }
    if (focused && IsKeyPressed(KEY_F1)) session.debug = !session.debug;
    if (!capture) {
        session.input = {};
        return;
    }

    if (IsKeyPressed(KEY_V))
        session.camera.mode = session.camera.mode == ViewMode::FirstPerson
                              ? ViewMode::ThirdPerson : ViewMode::FirstPerson;
    if (!changed_capture) {
        const Vector2 movement = GetMouseDelta();
        session.camera.look(-0.0025f * movement.x, -0.0025f * movement.y);
    }
    session.input.right = static_cast<float>(IsKeyDown(KEY_D)) - static_cast<float>(IsKeyDown(KEY_A));
    session.input.forward = static_cast<float>(IsKeyDown(KEY_W)) - static_cast<float>(IsKeyDown(KEY_S));
    session.input.jump = session.input.jump || IsKeyPressed(KEY_SPACE);
    session.input.sprint = IsKeyDown(KEY_LEFT_SHIFT) || IsKeyDown(KEY_RIGHT_SHIFT);
    session.input.crouch = IsKeyDown(KEY_C);
}

void smoke_input(Session &session, std::uint64_t tick) {
    session.input = {.right = tick > 90 && tick < 132 ? 1.0f : 0.0f,
                     .forward = tick < 90 ? 1.0f : 0.0f,
                     .jump = tick == 104, .sprint = tick >= 92 && tick < 103, .crouch = tick >= 150};
    if (tick == 105) {
        session.camera.mode = ViewMode::FirstPerson;
        session.camera.look(0.20f, 0.18f);
    }
    if (tick == 145) session.camera.mode = ViewMode::ThirdPerson;
}

void physics(lam::Ctx &ctx) {
    auto &session = ctx.res<Session>();
    auto &player = ctx.world().get<Player>(session.player);
    const auto tick = ctx.time().tick;
    if (session.smoke) smoke_input(session, tick);
    player.previous = player.body.feet;
    const auto input = session.input;
    session.input.jump = false;
    step_character(player.body, session.movement, input, session.camera.yaw, ctx.time().tick_dt,
                   session.city.solids);

    if (session.smoke) {
        session.stopped_at_barrier |= tick > 77 && tick < 90 && std::abs(player.body.velocity.z) < 0.01f
                                     && player.body.feet.z > 4.8f && player.body.feet.z < 5.2f;
        session.jumped |= player.body.feet.y > 0.55f;
        session.crouched |= player.body.crouched;
    }
}

void update_view(lam::Ctx &ctx) {
    auto &session = ctx.res<Session>();
    auto &world = ctx.world();
    const auto &player = world.get<Player>(session.player);
    const float alpha = ctx.app().paused() ? 1.0f : ctx.time().alpha;
    const Vec3 feet = player.previous + (player.body.feet - player.previous) * alpha;
    const float height = body_height(player.body, session.movement);
    const Vec3 eye = feet + Vec3{0, height - 0.10f, 0};
    session.view = camera_view(session.camera, eye, session.city.solids);
    const bool first_person = session.camera.mode == ViewMode::FirstPerson;
    for (std::size_t i = 0; i < avatar_parts.size(); ++i) {
        const auto &part = avatar_parts[i];
        const auto entity = session.avatar[i];
        const Vec3 angles{0, session.camera.yaw, 0};
        const Vec3 offset{part.offset.x, part.offset.y * height, part.offset.z};
        world.get<Transform3D>(entity) = {feet + rotate(offset, angles), angles,
                                        {part.scale.x, part.scale.y * height, part.scale.z}};
        // The obstruction fallback also places the camera at the character's eyes.
        const Vec3 camera_offset = session.view.eye - eye;
        world.get<MeshInstance>(entity).visible = !first_person && dot(camera_offset, camera_offset) > 0.10f;
    }
    session.first_person |= first_person;
    session.third_person |= !first_person;
}

void render(lam::Ctx &ctx) {
    if (!ctx.app().platform().has_gpu()) return;
    auto &session = ctx.res<Session>();
    session.stats = session.renderer.draw(ctx.world(), session.view, {}, session.debug);
}

void overlay(lam::Ctx &ctx) {
    if (!ctx.app().platform().has_gpu()) return;
    const auto &session = ctx.res<Session>();
    const auto &body = ctx.world().get<Player>(session.player).body;
    const int width = GetScreenWidth(), height = GetScreenHeight();
    constexpr Color panel{9, 15, 28, 223};
    constexpr Color text{228, 236, 250, 255};
    constexpr Color muted{154, 180, 203, 255};
    constexpr Color cyan{83, 240, 255, 255};

    DrawRectangle(20, 20, 256, 71, panel);
    DrawRectangle(20, 20, 3, 71, cyan);
    DrawText("ECHO CITY", 34, 29, 27, text);
    DrawText("THE SILENT APOCALYPSE", 35, 63, 13, muted);
    const char *fps = TextFormat("%d FPS", GetFPS());
    DrawText(fps, std::max(20, width - MeasureText(fps, 18) - 22), 27, 18, cyan);

    const char *mode = session.camera.mode == ViewMode::FirstPerson ? "First person" : "Third person";
    DrawRectangle(20, height - 59, std::max(0, std::min(650, width - 40)), 39, panel);
    DrawText(TextFormat("%s  |  WASD  Move   SPACE  Jump   V  Camera   F1  Debug   ESC  Pause", mode),
             30, height - 46, 13, text);

    if (session.camera.mode == ViewMode::FirstPerson && !ctx.app().paused()) {
        DrawLine(width / 2 - 5, height / 2, width / 2 + 5, height / 2, cyan);
        DrawLine(width / 2, height / 2 - 5, width / 2, height / 2 + 5, cyan);
    }
    if (session.debug) {
        DrawRectangle(20, 101, 303, 142, panel);
        DrawText("SIMULATION", 34, 112, 16, cyan);
        DrawText(TextFormat("Position  %.2f / %.2f / %.2f", body.feet.x, body.feet.y, body.feet.z),
                 34, 137, 14, text);
        DrawText(TextFormat("%s  |  %s  |  %llu ticks", body.grounded ? "Grounded" : "Airborne",
                            body.crouched ? "Crouched" : "Standing",
                            static_cast<unsigned long long>(ctx.time().tick)),
                 34, 160, 14, text);
        DrawText(TextFormat("%zu meshes   %zu triangles", session.stats.meshes, session.stats.triangles),
                 34, 183, 14, text);
        DrawText("World axes   X red / Y green / Z blue", 34, 206, 13, muted);
    }
    if (ctx.app().paused()) {
        DrawRectangle(0, 0, width, height, {6, 10, 21, 138});
        constexpr char title[] = "PAUSED";
        constexpr char hint[] = "Click or press Escape to resume";
        DrawText(title, (width - MeasureText(title, 38)) / 2, height / 2 - 38, 38, text);
        DrawText(hint, (width - MeasureText(hint, 17)) / 2, height / 2 + 12, 17, muted);
    }
}

class CityGame final : public lam::Plugin {
public:
    std::string_view name() const override { return "echo.city"; }

    void build(lam::App &app) override {
        app.insert_resource<Session>();
        app.register_component<Transform3D>().register_component<MeshInstance>().register_component<Player>();
        app.add_startup(setup, "echo.setup");
        app.add_system({.stage = lam::Stage::FrameBegin, .fn = desktop_input, .name = "echo.desktop_input",
                        .scope = lam::SystemScope::Once});
        app.add_system(lam::Stage::Physics, physics, "echo.character");
        app.add_system(lam::Stage::Update, update_view, "echo.camera");
        app.add_system(lam::Stage::Render, render, "echo.render");
        app.add_system(lam::Stage::RenderUI, overlay, "echo.overlay");
    }

    void shutdown(lam::App &app) override {
        auto &session = app.res<Session>();
        if (session.capturing && app.platform().has_gpu()) EnableCursor();
        session.renderer.release_textures();
    }
};

int smoke_result(lam::App &app) {
    const auto &session = app.res<Session>();
    const auto &player = app.main_world().get<Player>(session.player);
    const bool present = session.city.buildings >= 12 && session.city.meshes >= 100;
    const bool motion = session.stopped_at_barrier && session.jumped && session.crouched && player.body.grounded;
    const bool cameras = session.first_person && session.third_person;
    std::printf("EchoCity smoke: ticks=%llu buildings=%zu scene_meshes=%zu blocked=%d jumped=%d crouched=%d "
                "grounded=%d cameras=%d\n", static_cast<unsigned long long>(app.tick()), session.city.buildings,
                session.city.meshes, session.stopped_at_barrier, session.jumped, session.crouched,
                player.body.grounded, cameras);
    const bool rendered = !app.platform().has_gpu() || session.stats.meshes > 100;
    return present && motion && cameras && rendered && app.tick() >= 180 ? 0 : 2;
}

} // namespace
} // namespace echo

int main(int argc, char **argv) {
    lam::App app({.title = "ECHO CITY: The Silent Apocalypse", .audio = false,
                  .wait_for_startup_assets = false, .settings_file = ""}, argc, argv);
    app.add_plugin<lam::PlatformPlugin>(lam::PlatformConfig{.f11_fullscreen = false, .dev_hotkeys = false});
    app.add_plugin<echo::CityGame>();
    const int result = app.run();
    if (result || app.options().print_schedule || !app.options().has("--smoke")) return result;
    return echo::smoke_result(app);
}
