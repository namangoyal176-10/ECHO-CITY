#include "interiors.h"
#include "mobile.h"
#include "operations.h"

#include <algorithm>
#include <doctest/doctest.h>

using namespace echo;
using namespace lam::three;

namespace {
constexpr Bounds ground{{-30,-1,-30},{30,0,30}};
constexpr float step=1.f/60;
}

TEST_CASE("a vault clears a short barrier and refuses a blocked landing") {
    constexpr std::array clear{ground,Bounds{{-1,0,-1},{1,.82f,-.60f}}};
    constexpr std::array blocked{ground,clear[1],Bounds{{-1,0,-2.6f},{1,2.4f,-1.34f}}};
    CharacterBody player{{0,0,0},{},true};
    Parkour parkour;
    CHECK_FALSE(parkour.start_obstacle(player,{},0,blocked));
    REQUIRE(parkour.start_obstacle(player,{},0,clear));
    CHECK(parkour.state==Traversal::Vault);
    for (int i=0;i<90 && parkour.guided();++i) REQUIRE(parkour.tick(player,{},step,false,clear));
    CHECK(parkour.state==Traversal::Ground);
    CHECK(player.grounded);
    CHECK(player.feet.z<-1.5f);
}

TEST_CASE("a real ledge can be caught and climbed, released, or rejected under a ceiling") {
    constexpr Bounds ledge{{-1,0,-3},{1,1.30f,-.60f}};
    constexpr std::array clear{ground,ledge};
    constexpr std::array blocked{ground,ledge,Bounds{{-1,2.20f,-3},{1,3.6f,-.60f}}};
    Parkour parkour;
    CharacterBody player{{0,.23f,0},{0,.8f,0},false};
    CHECK_FALSE(parkour.start_obstacle(player,{},0,blocked));
    REQUIRE(parkour.start_obstacle(player,{},0,clear));
    CHECK(parkour.state==Traversal::Hang);
    CHECK_FALSE(parkour.tick(player,{},step,true,clear));
    CHECK(parkour.state==Traversal::Ground);
    REQUIRE(parkour.start_obstacle(player,{},0,clear));
    REQUIRE(parkour.mantle(player,{},clear));
    for (int i=0;i<90 && parkour.guided();++i) REQUIRE(parkour.tick(player,{},step,false,clear));
    CHECK(player.grounded);
    CHECK(player.feet.y==doctest::Approx(1.317f));
    CHECK(player.feet.z<-.9f);
}

TEST_CASE("dodge respects a wall and slide fits through low clearance") {
    OperatorState state;
    const CharacterSettings settings;
    Parkour parkour;
    CharacterBody player{{0,0,0},{},true};
    constexpr std::array wall{ground,Bounds{{.86f,0,-3},{1.06f,4,3}}};
    parkour.boost(Traversal::Dodge,{1,0,0},.21f);
    for (int i=0;i<30 && parkour.state!=Traversal::Ground;++i)
        parkour.step_boost(state,player,settings,step,wall,checkpoint,1);
    CHECK(parkour.state==Traversal::Ground);
    CHECK(player.feet.x==doctest::Approx(.54f));
    player={{0,0,0},{},true};
    constexpr std::array clearance{ground,Bounds{{.70f,1.22f,-3},{3,3,3}}};
    parkour.boost(Traversal::Slide,{1,0,0},.56f);
    for (int i=0;i<40 && parkour.state!=Traversal::Ground;++i)
        parkour.step_boost(state,player,settings,step,clearance,checkpoint,1);
    CHECK(player.feet.x>2.4f);
    CHECK(player.crouched);
}

TEST_CASE("a crouched landing reduces fall damage") {
    OperatorState plain,control;
    CharacterBody body{{0,.10f,0},{0,-11,0},false};
    auto controlled=body;
    REQUIRE(update_operator(plain,body,{}, {},0,step,{&ground,1}).landed);
    REQUIRE(update_operator(control,controlled,{}, {.crouch=true},0,step,{&ground,1}).landed);
    CHECK(plain.health<control.health);
    CHECK(control.health<100);
}

TEST_CASE("shield consumes energy, expires, and cannot be repeated during cooldown") {
    AbilityProgress progress;
    SuitAbilities suit;
    OperatorState state;
    CHECK(suit.activate(Ability::Shield,progress,state)==OperationEvent::Locked);
    progress.credits=3;
    CHECK(progress.upgrade(Ability::Shield));
    CHECK(progress.equip(Ability::Shield));
    CHECK(suit.activate(Ability::Shield,progress,state)==OperationEvent::Accepted);
    CHECK(state.energy==76);
    CHECK(suit.protection(progress)==doctest::Approx(.38f));
    CHECK(apply_damage(state,{25.f*suit.protection(progress)}));
    CHECK(state.health==doctest::Approx(90.5f));
    CHECK(suit.tick(3.5f));
    CHECK(suit.protection(progress)==1);
    CHECK(suit.activate(Ability::Shield,progress,state)==OperationEvent::Cooling);
    CHECK(progress.upgrade(Ability::Shield));
    CHECK_FALSE(suit.tick(8.f));
    CHECK(suit.activate(Ability::Shield,progress,state)==OperationEvent::Accepted);
    CHECK(suit.protection(progress)==doctest::Approx(.25f));
}

TEST_CASE("circuit observes preview, retry limit, time limit, and correct solutions") {
    Circuit circuit;
    circuit.start(2,2719);
    CHECK(circuit.length==5);
    CHECK(circuit.press(circuit.pattern[0])==Circuit::Result::Waiting);
    CHECK_FALSE(circuit.tick(3));
    const auto wrong=(circuit.pattern[0]+1)%4;
    CHECK(circuit.press(wrong)==Circuit::Result::Mismatch);
    CHECK_FALSE(circuit.tick(2));
    CHECK(circuit.press(wrong)==Circuit::Result::Failed);
    CHECK_FALSE(circuit.active);
    circuit.start(1,2719);
    CHECK(circuit.tick(22));
    circuit.start(0,817);
    CHECK(circuit.length==3);
    CHECK_FALSE(circuit.tick(3));
    for (unsigned i=0;i+1<circuit.length;++i) CHECK(circuit.press(circuit.pattern[i])==Circuit::Result::Correct);
    CHECK(circuit.press(circuit.pattern[circuit.length-1])==Circuit::Result::Solved);
}

TEST_CASE("ability upgrades persist with valid saves and migrated saves retain defaults") {
    const auto legacy=parse_progress("ECHO_PROGRESS_4 0 0 0 0 0 0 1 0 0 0 3");
    REQUIRE(legacy);
    CHECK(legacy->expedition.abilities.equipped==Ability::Dodge);
    CHECK(legacy->expedition.tracked==TrackedMission::Blackout);
    auto progress=*legacy;
    REQUIRE(progress.expedition.award(above_brief,2));
    CHECK_FALSE(progress.expedition.award(above_brief,2));
    CHECK(progress.expedition.abilities.upgrade(Ability::Shield));
    CHECK(progress.expedition.abilities.equip(Ability::Shield));
    CHECK(progress.expedition.abilities.upgrade(Ability::EchoRange));
    CHECK_FALSE(progress.expedition.abilities.equip(Ability::EchoRange));
    progress.expedition.tracked=TrackedMission::Machine;
    const auto saved=parse_progress(serialize_progress(progress));
    REQUIRE(saved);
    CHECK(saved->expedition.abilities.equipped==Ability::Shield);
    CHECK(saved->expedition.tracked==TrackedMission::Machine);
    CHECK(saved->expedition.abilities.levels==progress.expedition.abilities.levels);
    CHECK_FALSE(parse_progress("ECHO_PROGRESS_5 0 0 0 0 0 0 1 0 0 0 4 0 2 1 1 0 0 0 0"));
}

TEST_CASE("mobile suit activation does not steal the left stick or camera gesture") {
    const auto layout=touch_layout({0,0,1000,480},TouchScreen::Play);
    const auto button=std::ranges::find(layout.controls(),TouchAction::Ability,&TouchButton::action);
    REQUIRE(button!=layout.controls().end());
    TouchMapper mapper;
    const std::array points{TouchPoint{1,70,365},TouchPoint{2,590,214},
                           TouchPoint{3,button->rect.x+5,button->rect.y+5}};
    CHECK(mapper.input(points,layout).hit(TouchAction::Ability));
    auto next=points;
    next[0].x+=38;
    next[1].x+=52;
    const auto frame=mapper.input(next,layout);
    CHECK(frame.right>0);
    CHECK(frame.look_x>0);
    CHECK_FALSE(frame.hit(TouchAction::Ability));
}
