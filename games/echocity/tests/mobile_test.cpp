#include "mobile.h"
#include "character_style.h"
#include "interiors.h"
#include "save_writer.h"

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
    MobileSettings settings{.quality=Quality::High,.fps=60,.distance=2,.audio={.40f,.65f,.20f,true},.weather=Weather::Storm};
    REQUIRE(lam::write_file_atomic(settings_file,serialize_mobile_settings(settings)));
    const auto raw=lam::read_file(settings_file);
    REQUIRE(raw);
    const auto saved=parse_mobile_settings(*raw);
    REQUIRE(saved);
    CHECK(saved->quality==Quality::High);
    CHECK(saved->fps==60);
    CHECK(saved->weather==Weather::Storm);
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

TEST_CASE("Touch packets retain quick taps and cancellation discards stale movement and actions") {
    const auto layout=echo::touch_layout({0,0,1280,720},echo::TouchScreen::Play);
    echo::TouchMapper mapper;
    const auto echo_button=point(layout,A::Echo,4);
    const auto joy=layout.joystick;
    const echo::TouchPoint move{1,joy.x+joy.width*.5f,joy.y+joy.height*.5f};
    const echo::TouchPoint look{3,800,390};
    const std::array packets{
        echo::TouchPacket{.points={move,look},.count=2},
        echo::TouchPacket{.points={echo::TouchPoint{move.id,move.x+35,move.y-29}, echo::TouchPoint{look.id,830,370}, echo_button},.count=3},
        echo::TouchPacket{.points={echo::TouchPoint{move.id,move.x+35,move.y-29}, echo::TouchPoint{look.id,830,370}},.count=2}
    };
    const auto short_tap=mapper.input_packets(packets,layout);
    CHECK(short_tap.hit(A::Echo));
    CHECK_FALSE(short_tap.down(A::Echo));
    CHECK(short_tap.right>.3f);
    CHECK(short_tap.look_x>0);
    const std::array cancelled{echo::TouchPacket{.cancelled=true}};
    const auto stopped=mapper.input_packets(cancelled,layout);
    CHECK(stopped.right==0);
    CHECK(stopped.forward==0);
    CHECK(stopped.pressed==0);
    CHECK(mapper.input(std::array{echo_button},layout).hit(A::Echo));
}

TEST_CASE("Mobile settings migration retains legacy controls and rejects invalid settings") {
    const auto legacy=echo::parse_mobile_settings("ECHO_MOBILE_1 1 60 2 .6 .4 .8 0 1");
    REQUIRE(legacy);
    CHECK(legacy->fps==60);
    CHECK(legacy->weather==Weather::Rain);
    CHECK(legacy->camera_scale()==doctest::Approx(.0048f));
    auto updated=*legacy;
    updated.scale=2;
    updated.brightness=2;
    updated.opacity=0;
    const auto saved=echo::parse_mobile_settings(echo::serialize_mobile_settings(updated));
    REQUIRE(saved);
    CHECK(saved->render_scale()==1);
    CHECK(saved->brightness==2);
    CHECK(saved->button_opacity()==doctest::Approx(.44f));
    CHECK_FALSE(echo::parse_mobile_settings("ECHO_MOBILE_2 1 30 0 .6 .4 .8 0 1 1 1 2 9 1"));
}

TEST_CASE("The audio limiter leaves ordinary levels alone and bounds simultaneous peaks") {
    CHECK(echo::protect_audio_peak(.4f)==.4f);
    CHECK(echo::protect_audio_peak(-.4f)==-.4f);
    CHECK(echo::protect_audio_peak(1.f)>echo::protect_audio_peak(.8f));
    CHECK(echo::protect_audio_peak(4.f)<1.f);
    CHECK(echo::protect_audio_peak(-4.f)>-1.f);
}

TEST_CASE("Menu transition suppresses only old fingers and accepts a new button press immediately") {
    const auto play=echo::touch_layout({0,0,1280,720},echo::TouchScreen::Play);
    const auto pause=echo::touch_layout({0,0,1280,720},echo::TouchScreen::Pause);
    echo::TouchMapper mapper;
    const auto look=echo::TouchPoint{1,740,410};
    const auto first=point(play,A::Pause,2);
    CHECK(mapper.input(std::array{look,first},play).hit(A::Pause));
    mapper.transition();
    const auto resume=point(pause,A::Resume,4);
    const auto result=mapper.input(std::array{look,resume},pause);
    CHECK(result.hit(A::Resume));
    CHECK(result.look_x==0);
    CHECK_FALSE(mapper.input(std::array{look,resume},pause).hit(A::Resume));
}

TEST_CASE("One batched stream delivers jump, crouch, Echo and camera with a live joystick") {
    const auto layout=echo::touch_layout({0,0,1280,720},echo::TouchScreen::Play);
    echo::TouchMapper mapper;
    const auto x=layout.joystick.x+layout.joystick.width*.5f,y=layout.joystick.y+layout.joystick.height*.5f;
    const echo::TouchPoint stick{1,x,y},look{2,750,410};
    const auto jump=point(layout,A::Jump,3),echo_cue=point(layout,A::Echo,4),crouch=point(layout,A::Crouch,5);
    const auto drag=echo::TouchPoint{1,x+30,y-35},turn=echo::TouchPoint{2,780,398};
    const std::array packets{
        echo::TouchPacket{.points={stick,look},.count=2},
        echo::TouchPacket{.points={drag,turn,jump,echo_cue,crouch},.count=5},
        echo::TouchPacket{.points={drag,turn,crouch},.count=3}
    };
    const auto result=mapper.input_packets(packets,layout);
    CHECK(result.hit(A::Jump));
    CHECK(result.hit(A::Echo));
    CHECK(result.down(A::Crouch));
    CHECK(result.forward>.4f);
    CHECK(result.look_x>0);
    const auto release_stick=mapper.input(std::array{turn,crouch},layout);
    CHECK(release_stick.forward==0);
    CHECK(release_stick.down(A::Crouch));
}

TEST_CASE("Tutorial steps are event driven, replayable and skippable") {
    echo::MobileTutorial tutorial;
    CHECK(tutorial.prompt().empty());
    tutorial.start();
    tutorial.observe(echo::TutorialStep::Echo);
    CHECK(tutorial.next==echo::TutorialStep::Move);
    for (unsigned i=0;i<static_cast<unsigned>(echo::TutorialStep::Complete);++i)
        tutorial.observe(static_cast<echo::TutorialStep>(i));
    CHECK(tutorial.next==echo::TutorialStep::Complete);
    tutorial.start();
    CHECK(tutorial.next==echo::TutorialStep::Move);
    tutorial.skip();
    CHECK(tutorial.prompt().empty());
}

TEST_CASE("Save worker persists the latest state and keeps the last valid snapshot when the primary is damaged") {
    const auto stamp=std::chrono::steady_clock::now().time_since_epoch().count();
    const auto dir=std::filesystem::temp_directory_path()/("echocity-save-writer-"+std::to_string(stamp));
    REQUIRE(std::filesystem::create_directory(dir));
    struct Cleanup { std::filesystem::path folder; ~Cleanup() { std::filesystem::remove_all(folder); } } cleanup{dir};
    const auto path=(dir/"progress.txt").string();
    echo::SaveWriter writer;
    echo::Progress progress;
    const auto original=echo::serialize_progress(progress);
    REQUIRE(lam::write_file_atomic(path,original));
    progress.expedition.health_supplies=3;
    writer.submit(echo::SaveWriter::Slot::Progress,path,echo::serialize_progress(progress));
    const auto suit_path=(dir/"raven.txt").string();
    REQUIRE(lam::write_file_atomic(suit_path,echo::serialize_character_style({0,0,0})));
    const echo::CharacterStyle preferred{2,1,1};
    writer.submit(echo::SaveWriter::Slot::Character,suit_path,echo::serialize_character_style(preferred));
    writer.flush();
    const auto stored=echo::read_save_file(suit_path);
    REQUIRE(stored);
    CHECK(echo::parse_character_style(*stored)==preferred);
    const auto suit_backup=echo::read_save_file(suit_path+".bak");
    REQUIRE(suit_backup);
    CHECK(echo::parse_character_style(*suit_backup)==echo::CharacterStyle{});
    const auto backup=lam::read_file(path+".bak");
    REQUIRE(backup);
    CHECK(*backup==original);
    REQUIRE(lam::write_file_atomic(path,"damaged data"));
    progress.expedition.health_supplies=4;
    writer.submit(echo::SaveWriter::Slot::Progress,path,echo::serialize_progress(progress));
    writer.flush();
    const auto latest=lam::read_file(path);
    const auto preserved=lam::read_file(path+".invalid");
    const auto unchanged=lam::read_file(path+".bak");
    REQUIRE(latest);
    REQUIRE(preserved);
    REQUIRE(unchanged);
    CHECK(*latest==echo::serialize_progress(progress));
    CHECK(*preserved=="damaged data");
    CHECK(*unchanged==original);
    CHECK(writer.take_error().empty());
}

TEST_CASE("An oversized save stays untouched and reports a bounded read failure") {
    const auto stamp=std::chrono::steady_clock::now().time_since_epoch().count();
    const auto dir=std::filesystem::temp_directory_path()/("echocity-large-save-"+std::to_string(stamp));
    REQUIRE(std::filesystem::create_directory(dir));
    struct Cleanup { std::filesystem::path folder; ~Cleanup() { std::filesystem::remove_all(folder); } } cleanup{dir};
    const auto path=(dir/"progress.txt").string();
    const std::string oversized(5000,'x');
    REQUIRE(lam::write_file_atomic(path,oversized));
    CHECK_FALSE(echo::read_save_file(path));
    echo::SaveWriter writer;
    writer.submit(echo::SaveWriter::Slot::Progress,path,echo::serialize_progress(echo::Progress{}));
    writer.flush();
    const auto raw=lam::read_file(path);
    REQUIRE(raw);
    CHECK(*raw==oversized);
    CHECK_FALSE(writer.take_error().empty());
}

TEST_CASE("mission journal buttons work independently of the existing gameplay pad") {
    using echo::TouchAction;
    const auto play=echo::touch_layout({0,0,940,480},echo::TouchScreen::Play);
    CHECK(play.controls().size()==10);
    const auto journal=echo::touch_layout({0,0,940,480},echo::TouchScreen::Journal);
    REQUIRE(journal.controls().size()==echo::journal_buttons.size()+1);
    CHECK(journal.controls().back().action==TouchAction::TrackOperation);
    echo::TouchMapper mapper;
    for (const auto &button:journal.controls()) {
        const auto hit=mapper.input(std::array{echo::TouchPoint{1,button.rect.x+2,button.rect.y+2}},journal);
        CHECK(hit.hit(button.action));
        mapper.input({},journal);
    }
}
