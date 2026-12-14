#include "city.h"
#include "gameplay.h"
#include "interface.h"
#include "raven.h"
#include "soundscape.h"

#include <algorithm>
#include <cmath>
#include <cstdio>
#include <string_view>

#include <lam/core/app.h>
#include <lam/core/platform.h>
#include <lam/core/raylib_platform.h>
#include <raylib.h>

namespace echo {
namespace {
using namespace lam::three;

struct Player {
    CharacterBody body{checkpoint};
    Vec3 previous = body.feet;
    OperatorState operator_state;
};

struct Session {
    Renderer renderer;
    City city;
    Raven raven;
    Soundscape audio;
    CharacterSettings movement{.gravity = 22.f, .jump_speed = 7.8f, .acceleration = 25.f, .braking = 31.f};
    CharacterInput input;
    CameraRig camera{.pitch = -.13f};
    CameraFollow follow;
    PerspectiveView view;
    RenderStats stats;
    lam::Entity player;
    MenuItem selected = MenuItem::Resume;
    float sensitivity = 1;
    double pose_time = 0;
    bool capturing = false;
    bool debug = false;
    bool low_quality = false;
    bool muted = false;
    bool sound_enabled = true;
    bool smoke = false;
    bool stopped_at_barrier = false;
    bool jumped = false;
    bool crouched = false;
    bool spent_energy = false;
    bool first_person = false;
    bool third_person = false;
};

void setup(lam::Ctx &ctx) {
    auto &session = ctx.res<Session>();
    const auto &options = ctx.app().options();
    session.smoke = options.has("--smoke");
    session.low_quality = options.has("--low");
    const bool graphics = ctx.app().platform().has_gpu();
    if (graphics) SetWindowMinSize(640, 400);
    session.sound_enabled = graphics && ctx.app().config().audio && IsAudioDeviceReady();
    session.muted = !session.sound_enabled;
    auto &world = ctx.world();
    const auto art = make_art(session.renderer, graphics);
    session.city = build_city(world, art);
    session.raven.create(world, art);
    session.player = world.create();
    world.add<Player>(session.player);
    if (session.sound_enabled) session.audio.start();
}

void toggle_pause(lam::App &app, Session &session) {
    app.set_paused(!app.paused());
    session.selected = MenuItem::Resume;
}

void desktop_input(lam::Ctx &ctx) {
    auto &app = ctx.app();
    auto &session = ctx.res<Session>();
    if (!app.platform().has_gpu()) return;

    if (!app.options().hidden && !session.smoke) {
        const bool focused = IsWindowFocused();
        if (!focused && session.capturing) {
            app.set_paused(true);
            session.selected = MenuItem::Resume;
        }
        if (focused) {
            if (IsKeyPressed(KEY_F1)) session.debug = !session.debug;
            if (IsKeyPressed(KEY_F2)) session.low_quality = !session.low_quality;
            if (session.sound_enabled && IsKeyPressed(KEY_M)) session.muted = !session.muted;
            if (IsKeyPressed(KEY_MINUS)) session.sensitivity = std::max(.40f, session.sensitivity - .15f);
            if (IsKeyPressed(KEY_EQUAL)) session.sensitivity = std::min(2.20f, session.sensitivity + .15f);

            if (IsKeyPressed(KEY_ESCAPE)) toggle_pause(app, session);
            else if (app.paused()) {
                if (IsKeyPressed(KEY_TAB) || IsKeyPressed(KEY_UP) || IsKeyPressed(KEY_DOWN))
                    session.selected = session.selected == MenuItem::Resume ? MenuItem::Quit : MenuItem::Resume;

                if (IsKeyPressed(KEY_ENTER)) {
                    if (session.selected == MenuItem::Quit) app.quit(0);
                    else toggle_pause(app, session);
                } else if (IsMouseButtonPressed(MOUSE_BUTTON_LEFT)) {
                    const auto layout = pause_layout(GetScreenWidth(), GetScreenHeight());
                    const auto pointer = GetMousePosition();
                    if (CheckCollisionPointRec(pointer, layout.quit)) app.quit(0);
                    else if (CheckCollisionPointRec(pointer, layout.resume)) toggle_pause(app, session);
                }
            }
        }

        const bool capture = focused && !app.paused() && !app.quitting();
        const bool changed = capture != session.capturing;
        if (changed) {
            session.capturing = capture;
            if (capture) DisableCursor();
            else EnableCursor();
        }
        if (capture) {
            if (IsKeyPressed(KEY_V))
                session.camera.mode = session.camera.mode == ViewMode::FirstPerson
                                      ? ViewMode::ThirdPerson : ViewMode::FirstPerson;
            if (!changed) {
                const auto mouse = GetMouseDelta();
                const float scale = .0019f * session.sensitivity;
                session.camera.look(-scale * mouse.x, -scale * mouse.y);
            }
            session.input.right = static_cast<float>(IsKeyDown(KEY_D)) - static_cast<float>(IsKeyDown(KEY_A));
            session.input.forward = static_cast<float>(IsKeyDown(KEY_W)) - static_cast<float>(IsKeyDown(KEY_S));
            session.input.jump = session.input.jump || IsKeyPressed(KEY_SPACE);
            session.input.sprint = IsKeyDown(KEY_LEFT_SHIFT) || IsKeyDown(KEY_RIGHT_SHIFT);
            session.input.crouch = IsKeyDown(KEY_C);
        } else session.input = {};
    }

    session.audio.update(session.muted, app.paused());
}

void smoke_input(Session &session, std::uint64_t tick) {
    session.input = {.right = tick > 90 && tick < 132 ? 1.0f : 0.0f,
                     .forward = tick < 90 ? 1.0f : 0.0f,
                     .jump = tick == 104, .sprint = tick >= 92 && tick < 103, .crouch = tick >= 150};
    if (tick == 105) {
        session.camera.mode = ViewMode::FirstPerson;
        session.camera.look(.20f,.18f);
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
    const auto events = update_operator(player.operator_state, player.body, session.movement, input,
                                        session.camera.yaw, ctx.time().tick_dt, session.city.solids);
    if (events.respawned) {
        player.previous = player.body.feet;
        session.follow = {};
    }
    session.audio.play(events, session.muted, player.operator_state.sprinting);

    if (session.smoke) {
        session.stopped_at_barrier |= tick > 77 && tick < 90 && std::abs(player.body.velocity.z) < .01f
                                     && player.body.feet.z > 4.8f && player.body.feet.z < 5.2f;
        session.jumped |= player.body.feet.y > .55f;
        session.crouched |= player.body.crouched;
        session.spent_energy |= player.operator_state.energy < 99.f;
    }
}

void update_view(lam::Ctx &ctx) {
    auto &session = ctx.res<Session>();
    auto &world = ctx.world();
    const auto &player = world.get<Player>(session.player);
    const bool paused = ctx.app().paused();
    const float alpha = paused ? 1.f : ctx.time().alpha;
    const Vec3 feet = player.previous + (player.body.feet - player.previous) * alpha;
    const float height = body_height(player.body, session.movement);
    const float dt = paused ? 0.f : ctx.time().frame_dt;
    session.pose_time += static_cast<double>(dt);
    session.view = follow_camera(session.camera, feet, height - .10f, session.city.solids, session.follow, dt);
    const bool first_person = session.camera.mode == ViewMode::FirstPerson;
    const bool body_visible = !first_person && session.follow.fraction >= .20f;
    session.raven.pose(world, feet, session.camera.yaw, height, player.body, player.operator_state,
                       session.pose_time, body_visible);
    session.first_person |= first_person;
    session.third_person |= !first_person;
}

void render(lam::Ctx &ctx) {
    if (!ctx.app().platform().has_gpu()) return;
    auto &session = ctx.res<Session>();
    const Atmosphere air{.fog = {44, 56, 80}, .toward_light = {-.44f,.81f,-.35f}, .ambient = .62f,
                         .fog_start = 22, .fog_end = session.low_quality ? 66.f : 92.f,
                         .night_sky = true, .low_detail = session.low_quality};
    session.stats = session.renderer.draw(ctx.world(), session.view, air, session.debug);
}

void overlay(lam::Ctx &ctx) {
    if (!ctx.app().platform().has_gpu()) return;
    const auto &session = ctx.res<Session>();
    const auto &player = ctx.world().get<Player>(session.player);
    draw_interface(player.operator_state, player.body, session.camera.mode, session.stats,
                   static_cast<unsigned long long>(ctx.time().tick), session.debug, ctx.app().paused(),
                   session.low_quality, session.muted, session.sensitivity, session.selected);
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
        session.audio.stop();
        session.renderer.release_textures();
    }
};

int smoke_result(lam::App &app) {
    const auto &session = app.res<Session>();
    const auto &player = app.main_world().get<Player>(session.player);
    const bool present = session.city.buildings >= 15 && session.city.vehicles >= 4;
    const bool motion = session.stopped_at_barrier && session.jumped && session.crouched &&
                        player.body.grounded && session.spent_energy;
    const bool cameras = session.first_person && session.third_person;
    std::printf("EchoCity smoke: ticks=%llu buildings=%zu vehicles=%zu scene_meshes=%zu blocked=%d jumped=%d "
                "crouched=%d grounded=%d cameras=%d energy_used=%d drawn=%zu triangles=%zu culled=%zu\n",
                static_cast<unsigned long long>(app.tick()), session.city.buildings, session.city.vehicles,
                session.city.meshes, session.stopped_at_barrier, session.jumped, session.crouched,
                player.body.grounded, cameras, session.spent_energy, session.stats.meshes,
                session.stats.triangles, session.stats.culled);
    const bool rendered = !app.platform().has_gpu() || session.stats.meshes > 15;
    return present && motion && cameras && rendered && app.tick() >= 180 ? 0 : 2;
}

} // namespace
} // namespace echo

int main(int argc, char **argv) {
    const bool audio = std::none_of(argv + 1, argv + argc,
                                    [](const char *arg) { return std::string_view(arg) == "--mute"; });
    lam::App app({.title = "ECHO CITY: The Silent Apocalypse", .audio = audio,
                  .wait_for_startup_assets = false, .settings_file = ""}, argc, argv);
    app.add_plugin<lam::PlatformPlugin>(lam::PlatformConfig{.f11_fullscreen = false, .dev_hotkeys = false});
    app.add_plugin<echo::CityGame>();
    const int result = app.run();
    if (result || app.options().print_schedule || !app.options().has("--smoke")) return result;
    return echo::smoke_result(app);
}
