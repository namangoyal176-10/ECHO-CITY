#include "mobile.h"
#include "interiors.h"

#include <chrono>
#include <filesystem>

#include <doctest/doctest.h>
#include <lam/core/fs.h>

namespace {
using namespace echo;
using A=TouchAction;

TouchPoint point(const TouchLayout &layout,A action,int id) {
    for (const auto &button:layout.controls())
        if (button.action==action)
            return {id,button.rect.x+button.rect.width*.5f,button.rect.y+button.rect.height*.5f};
    FAIL("Action missing from layout");
    return {};
}

TEST_CASE("Cutout-aware landscape controls do not overlap") {
    for (const ScreenRect safe:std::array{ScreenRect{35,10,760,390},ScreenRect{86,12,2010,819},ScreenRect{5,2,640,345}}) {
        const auto layout=touch_layout(safe,TouchScreen::Play);
        for (const auto a:layout.controls()) {
            CHECK(safe.contains(a.rect.x,a.rect.y));
            CHECK(safe.contains(a.rect.x+a.rect.width,a.rect.y+a.rect.height));
            for (const auto b:layout.controls()) {
                if (a.action==b.action) continue;
                const bool overlaps=a.rect.x<b.rect.x+b.rect.width && a.rect.x+a.rect.width>b.rect.x &&
                                    a.rect.y<b.rect.y+b.rect.height && a.rect.y+a.rect.height>b.rect.y;
                CHECK_FALSE(overlaps);
            }
        }
    }
}

TEST_CASE("Joystick, camera and action fingers retain ownership across pointer reordering") {
    const auto layout=touch_layout({0,0,1280,720},TouchScreen::Play);
    TouchMapper input;
    const auto joy=layout.joystick;
    const TouchPoint move{88,joy.x+joy.width*.5f,joy.y+joy.height*.5f},look{955,726,410};
    const auto jump=point(layout,A::Jump,9);
    const auto echo=point(layout,A::Echo,10);
    auto result=input.input(std::array{move,look,jump,echo},layout);
    CHECK(result.hit(A::Jump));
    CHECK(result.hit(A::Echo));
    CHECK(result.look_x==0);
    CHECK(result.forward==0);

    result=input.input(std::array{echo,TouchPoint{look.id,look.x+30,look.y-20},jump,
                                 TouchPoint{move.id,move.x+30,move.y-20}},layout);
    CHECK(result.right>.25f);
    CHECK(result.forward>.15f);
    CHECK(result.look_x>0);
    CHECK(result.look_y<0);
    CHECK_FALSE(result.hit(A::Jump));
    CHECK(result.down(A::Echo));
    CHECK_FALSE(input.input(std::array{look},layout).down(A::Echo));
    CHECK(input.input(std::array{look,echo},layout).hit(A::Echo));
}

TEST_CASE("Menu transitions reject fingers still held from the previous screen") {
    TouchMapper input;
    const auto paused=touch_layout({0,0,900,500},TouchScreen::Pause);
    const auto resume=point(paused,A::Resume,7);
    input.reset();
    CHECK_FALSE(input.input(std::array{resume},paused).hit(A::Resume));
    input.input({},paused);
    CHECK(input.input(std::array{resume},paused).hit(A::Resume));
    CHECK_FALSE(input.input(std::array{resume},paused).hit(A::Resume));
}

TEST_CASE("Foreground loss pauses gameplay once and audio focus is independent") {
    MobileLifecycle state;
    CHECK_FALSE(state.update(true,true,true,true));
    CHECK(state.playable);
    CHECK(state.audio);
    CHECK_FALSE(state.update(true,true,true,false));
    CHECK(state.playable);
    CHECK_FALSE(state.audio);
    CHECK(state.update(false,true,true,false));
    CHECK_FALSE(state.update(false,false,false,false));
    CHECK_FALSE(state.playable);
    CHECK_FALSE(state.update(true,true,false,true));
    CHECK_FALSE(state.audio);
    CHECK_FALSE(state.update(true,true,true,true));
    CHECK(state.audio);
}

TEST_CASE("Private-directory saves and settings round trip and reject malformed options") {
    const auto stamp=std::chrono::steady_clock::now().time_since_epoch().count();
    const auto dir=std::filesystem::temp_directory_path()/("echocity-mobile-"+std::to_string(stamp));
    REQUIRE(std::filesystem::create_directory(dir));
    struct Clean { std::filesystem::path dir; ~Clean() { std::filesystem::remove_all(dir); } } clean{dir};
    const auto settings_file=lam::join_path(dir.string(),"mobile-settings-v1.txt");
    const auto progress_file=lam::join_path(dir.string(),"exploration-v1.txt");
    MobileSettings settings{.quality=Quality::High,.fps=60,.distance=2,.audio={.40f,.65f,.20f,true},.rain=true};
    REQUIRE(lam::write_file_atomic(settings_file,serialize_mobile_settings(settings)));
    const auto raw=lam::read_file(settings_file);
    REQUIRE(raw);
    const auto saved=parse_mobile_settings(*raw);
    REQUIRE(saved);
    CHECK(saved->quality==Quality::High);
    CHECK(saved->fps==60);
    CHECK(saved->rain);
    CHECK(saved->audio.master==doctest::Approx(.40f));
    CHECK(saved->audio.muted);
    CHECK(saved->fog_distance()==100);
    CHECK_FALSE(parse_mobile_settings("ECHO_MOBILE_1 2 120 2 0.5 0.5 0.5 0 0"));
    CHECK_FALSE(parse_mobile_settings("ECHO_MOBILE_1 0 30 2 1.5 0.5 0.5 0 0"));
    Progress progress;
    progress.expedition.signal=SignalStage::ReturnFragment;
    progress.expedition.health_supplies=2;
    progress.exploration.visit(landmarks[4].respawn);
    REQUIRE(lam::write_file_atomic(progress_file,serialize_progress(progress)));
    const auto progress_raw=lam::read_file(progress_file);
    REQUIRE(progress_raw);
    const auto restored=parse_progress(*progress_raw);
    REQUIRE(restored);
    CHECK(restored->expedition.signal==SignalStage::ReturnFragment);
    CHECK(restored->expedition.health_supplies==2);
    CHECK(restored->exploration.checkpoint_index==4);
}
}
