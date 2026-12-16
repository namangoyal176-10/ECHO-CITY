#include "combat.h"
#include "interiors.h"
#include "security.h"
#include "mobile.h"
#include <algorithm>
#include <doctest/doctest.h>

using namespace echo;
using namespace lam::three;

TEST_CASE("arsenal unlocks only released slots and switching preserves independent ammunition") {
    Arsenal kit;
    CHECK_FALSE(kit.unlock(Weapon::Shadow));
    CHECK_FALSE(kit.select(Weapon::Emp));
    REQUIRE(kit.unlock(Weapon::Pulse));
    REQUIRE(kit.unlock(Weapon::Plasma));
    REQUIRE(kit.select(Weapon::Pulse));
    Combat combat;
    REQUIRE(combat.fire(kit,{},{0,0,-1})==Trigger::Fired);
    CHECK(kit.slots[0].rounds==15);
    CHECK(combat.fire(kit,{},{0,0,-1})==Trigger::None);
    REQUIRE(kit.select(Weapon::Plasma));
    combat.tick(kit,.20f);
    REQUIRE(combat.fire(kit,{},{0,0,-1})==Trigger::Fired);
    CHECK(kit.slots[0].rounds==15);
    CHECK(kit.slots[1].rounds==5);
    CHECK(std::ranges::count_if(combat.bolts,[](Bolt b){return b.ttl>0 && b.weapon==Weapon::Plasma;})==4);
    CHECK(kit.valid());
}

TEST_CASE("reload transfers only missing rounds and upgrades are earned once") {
    Arsenal kit;
    REQUIRE(kit.unlock(Weapon::Pulse));
    REQUIRE(kit.select(Weapon::Pulse));
    kit.slots[0].rounds=3;
    kit.slots[0].reserve=5;
    Combat combat;
    REQUIRE(combat.begin_reload(kit));
    CHECK_FALSE(combat.tick(kit,1.f));
    CHECK(combat.tick(kit,.20f));
    CHECK(kit.slots[0].rounds==8);
    CHECK(kit.slots[0].reserve==0);
    CHECK_FALSE(combat.begin_reload(kit));
    kit.reward(12);
    CHECK(kit.purchase(Weapon::Pulse,Upgrade::Capacity));
    CHECK(kit.capacity(Weapon::Pulse)==21);
    CHECK_FALSE(kit.purchase(Weapon::Pulse,Upgrade::Capacity));
    CHECK_FALSE(kit.purchase(Weapon::Pulse,Upgrade::Utility));
    CHECK(kit.purchase(Weapon::Pulse,Upgrade::Reload));
    CHECK(kit.purchase(Weapon::Pulse,Upgrade::Damage));
    CHECK(kit.buy_finish(Weapon::Pulse));
    CHECK(kit.salvage==0);
    CHECK(kit.refill(Weapon::Pulse,500)==64);
    REQUIRE(combat.begin_reload(kit));
    CHECK(combat.tick(kit,.9f));
    CHECK(kit.slots[0].rounds==21);
}

TEST_CASE("swept energy contacts the nearest target or intervening cover") {
    constexpr std::array targets{Target{4,{{-1,0,-22},{1,2,-20}},{}},
                                 Target{6,{{-1,0,-12},{1,2,-10}},Bounds{{-.2f,.8f,-11},{.2f,1.3f,-10.8f}}}};
    constexpr std::array wall{Bounds{{-6,-2,-7},{6,5,-6.95f}}};
    const auto blocked=cast_energy({0,1,0},{0,1,-40},wall,targets);
    CHECK(blocked.blocked);
    CHECK_FALSE(blocked.target);
    const auto clear=cast_energy({0,1,0},{0,1,-40},{},targets);
    CHECK(clear.target==6);
    CHECK(clear.core);
    Combat combat;
    Bolt bolt{{0,1,0},{0,0,-400},1.f,24.f,0.f,Weapon::Pulse};
    const auto impact=combat.advance(bolt,.11f,wall,targets);
    REQUIRE(impact);
    CHECK(bolt.ttl==0);
    CHECK(bolt.point.z==doctest::Approx(-6.95f));
    CHECK(impact->id==static_cast<std::size_t>(-1));
}

TEST_CASE("Hunter armor and Echo exposure differ and EMP has finite shutdown") {
    Robot armored;
    armored.kind=RobotKind::Hunter;
    armored.health=robot_health(armored.kind);
    auto exposed=armored;
    Hit shot{0,{},Weapon::Pulse,20,0,false};
    CHECK(hit_robot(armored,shot,{0,0,4})==RobotHit::Damage);
    shot.core=true;
    CHECK(hit_robot(exposed,shot,{0,0,4})==RobotHit::Damage);
    CHECK(armored.health>exposed.health);
    shot={0,{},Weapon::Emp,12,1.f,false};
    CHECK(hit_robot(armored,shot,{0,0,4})==RobotHit::Jammed);
    CHECK(armored.behavior==Behavior::Shutdown);
    Navigation route;
    NoiseField sound;
    for (int i=0;i<25;++i) update_robot(armored,route,{{1,0,1}},sound,{},.05f,0.f);
    CHECK(armored.behavior==Behavior::Recover);
    shot.damage=999;
    CHECK(hit_robot(armored,shot,{})==RobotHit::Defeated);
    CHECK(hit_robot(armored,shot,{})==RobotHit::Ignored);

    AbilityProgress upgrades;
    upgrades.credits=1;
    REQUIRE(upgrades.upgrade(Ability::Shield));
    SuitAbilities shield;
    OperatorState raven;
    REQUIRE(shield.activate(Ability::Shield,upgrades,raven)==OperationEvent::Accepted);
    CHECK(apply_damage(raven,{30.f*shield.protection(upgrades)}));
    CHECK(raven.health==doctest::Approx(88.6f));
}

TEST_CASE("Operation Blackout rewards completion once and progress reads v6 saves") {
    const auto legacy=parse_progress("ECHO_PROGRESS_6 0 0 0 0 0 0 1 0 0 0 5 0 0 1 1 0 0 0 0");
    REQUIRE(legacy);
    CHECK_FALSE(legacy->expedition.arsenal.owns(Weapon::Pulse));
    auto progress=*legacy;
    auto &state=progress.expedition;
    OperatorState raven;
    CHECK(state.apply({Use::CombatRifle,{},"Weapon"},raven)==Reply::Denied);
    REQUIRE(state.apply({Use::CombatBrief,{},"Brief"},raven)==Reply::Granted);
    REQUIRE(state.apply({Use::CombatRifle,{},"Weapon"},raven)==Reply::Pickup);
    CHECK(state.arsenal.owns(Weapon::Pulse));
    CHECK(state.operation.guard_down(1));
    CHECK_FALSE(state.operation.guard_down(1));
    CHECK_FALSE(state.operation.scan());
    CHECK(state.operation.guard_down(0));
    Action hatch{Use::Door,combat_hatch,"Vault",{},0,0,false,false,0,64,combat_archive_index,BlackoutStage::Retrieve};
    CHECK_FALSE(state.allowed(hatch));
    REQUIRE(discover_echo_site(state,progress.exploration,hatch));
    CHECK(state.allowed(hatch));
    REQUIRE(state.apply({Use::CombatModule,{},"Power"},raven)==Reply::Pickup);
    REQUIRE(state.apply({Use::CombatDisable,{},"NEXUS"},raven)==Reply::Granted);
    CHECK(state.apply({Use::Checkpoint,{},"Upload"},raven,true)==Reply::Complete);
    CHECK(state.arsenal.owns(Weapon::Emp));
    CHECK_FALSE(state.operation.upload(state.arsenal));
    state.tracked=TrackedMission::Operation;
    REQUIRE(state.arsenal.select(Weapon::Emp));
    REQUIRE(state.arsenal.purchase(Weapon::Emp,Upgrade::Utility));
    const auto restored=parse_progress(serialize_progress(progress));
    REQUIRE(restored);
    CHECK(restored->expedition.operation.stage==BlackoutStage::Complete);
    CHECK(restored->expedition.operation.defeated==3);
    CHECK(restored->expedition.arsenal.selected==Weapon::Emp);
    CHECK(restored->expedition.arsenal.slots[2].has(Upgrade::Utility));
}

TEST_CASE("mobile holds combat actions alongside independent move and look fingers") {
    const auto layout=touch_layout({0,0,960,460},TouchScreen::Play,true);
    const auto at=[&](TouchAction action,int id) {
        const auto button=std::ranges::find(layout.controls(),action,&TouchButton::action);
        REQUIRE(button!=layout.controls().end());
        return TouchPoint{id,button->rect.x+5,button->rect.y+5};
    };
    std::array fingers{TouchPoint{1,90,359},TouchPoint{2,623,220},at(TouchAction::Fire,3),at(TouchAction::Aim,4)};
    TouchMapper mapper;
    const auto initial=mapper.input(fingers,layout);
    CHECK(initial.hit(TouchAction::Aim));
    CHECK(initial.down(TouchAction::Fire));
    fingers[0].x+=33;
    fingers[1].x+=37;
    std::swap(fingers[1],fingers[3]);
    const auto moved=mapper.input(fingers,layout);
    CHECK(moved.right>0);
    CHECK(moved.look_x>0);
    CHECK(moved.down(TouchAction::Fire));
    CHECK_FALSE(moved.hit(TouchAction::Aim));
}
