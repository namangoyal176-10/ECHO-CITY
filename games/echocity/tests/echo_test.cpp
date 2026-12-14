#include "echo_vision.h"
#include "security.h"

#include <doctest/doctest.h>

namespace {
using namespace echo;

TEST_CASE("Echo Vision uses suit energy, sweeps once and recovers on cooldown") {
    OperatorState player;
    EchoVision vision;
    player.energy=19;
    CHECK(vision.activate(player,{})==EchoResult::LowEnergy);
    CHECK(vision.cooldown()==0);
    CHECK(player.energy==19);
    player.energy=100;
    CHECK(vision.activate(player,{1,0,0})==EchoResult::Activated);
    CHECK(player.energy==80);
    CHECK(player.recovery>1);
    CHECK(vision.cooldown()==10);
    CHECK(vision.activate(player,{})==EchoResult::Cooling);
    vision.record({{26,0,0},ScanKind::Enemy,0,"Sentinel"});
    vision.record({{1,0,25.01f},ScanKind::Resource,0,"Medkit"});
    REQUIRE(vision.hits().size()==1);
    CHECK_FALSE(vision.reached(vision.hits().front()));
    CHECK_FALSE(vision.step(EchoVision::sweep_seconds));
    CHECK(vision.reached(vision.hits().front()));
    CHECK_FALSE(vision.step(4.99f));
    CHECK(vision.active());
    CHECK_FALSE(vision.step(.02f));
    CHECK_FALSE(vision.active());
    CHECK_FALSE(vision.reached(vision.hits().front()));
    CHECK(vision.step(5.f));
    CHECK_FALSE(vision.step(.1f));
    CHECK(vision.activate(player,{})==EchoResult::Activated);
    vision.cancel();
    CHECK_FALSE(vision.active());
    CHECK(vision.activate(player,{})==EchoResult::Cooling);
}

TEST_CASE("Individual upgrade modifiers tune range, duration, energy, cooldown and noise") {
    const EchoUpgrades upgrades{.extra_range=5,.extra_duration=2,.energy_discount=4,.cooldown_discount=1,.noise_discount=7};
    const auto tuning=upgrades.apply();
    CHECK(tuning.radius==30);
    CHECK(tuning.duration==7);
    CHECK(tuning.energy==16);
    CHECK(tuning.cooldown==9);
    CHECK(tuning.noise==11);
}

TEST_CASE("Scan index reveals present resources and real objectives in three-dimensional range") {
    const std::array actions{
        Action{Use::Health,{3,0,4},"Medkit",{},0,12},
        Action{Use::Energy,{4,0,5},"Energy",{},0,13},
        Action{Use::Terminal,{1,25,1},"Above radius"},
        Action{Use::Checkpoint,{25,0,0},"Checkpoint"},
        Action{Use::Door,{22,0,18},"Outside sphere"},
        Action{Use::Fragment,{1,0,1},"Gated fragment",{},0,25},
        Action{Use::Card,{-7,0,0},"Access card",{},0,0}
    };
    ScanIndex index;
    index.build(actions);
    Expedition mission;
    mission.collected=1ull<<13;
    OperatorState player;
    EchoVision vision;
    REQUIRE(vision.activate(player,{})==EchoResult::Activated);
    index.reveal(vision,actions,mission,25);
    REQUIRE(vision.hits().size()==3);
    CHECK(vision.hits()[0].kind==ScanKind::Objective);
    CHECK(vision.hits()[1].kind==ScanKind::Resource);
    CHECK(vision.hits()[2].kind==ScanKind::Checkpoint);
}

TEST_CASE("Robot hearing varies by type and cover, and highlights expire") {
    NoiseField field;
    field.emit({0,0,4},NoiseKind::Walk);
    CHECK_FALSE(field.hear({}, {},RobotKind::Watcher));
    field.emit({0,0,0},NoiseKind::Echo,18);
    CHECK(field.hear({0,1,-7},{},RobotKind::Watcher).has_value());
    CHECK_FALSE(field.hear({0,1,-11},{},RobotKind::Watcher));
    CHECK_FALSE(field.hear({0,1,-19},{},RobotKind::Sentinel));
    CHECK(field.hear({0,1,-19},{},RobotKind::Hunter).has_value());
    constexpr Bounds partition{{-2,-1,-3},{2,3,-2}};
    CHECK_FALSE(field.hear({0,1,-9},std::span(&partition,1),RobotKind::Sentinel));

    Robot robot;
    robot.position={0,0,-10};
    Navigation nav;
    highlight_robot(robot,.45f);
    REQUIRE(robot.outlined>.4f);
    update_robot(robot,nav,{{5,0,-8}},field,{},.12f,.12f);
    CHECK(robot.behavior==Behavior::Suspicious);
    CHECK(robot.last_known.z==0);
    for (int i=0;i<6;++i) update_robot(robot,nav,{{5,0,-8}},field,{},.1f,0);
    CHECK(robot.outlined==0);
}

TEST_CASE("Forgotten Signal requires a scan, persists and delivers independently") {
    Progress progress;
    OperatorState player;
    auto &mission=progress.expedition;
    const Action relay{Use::SignalRelay,signal_relay,"Relay"};
    const Action secret{Use::Door,{43,0,68},"Concealed door",{},0,0,false,false,1};
    const Action chamber{Use::Door,{49,0,73},"Archive bulkhead",{},0,0,false,false,2};
    const Action card{Use::SignalCard,{},"Card",{},0,24};
    const Action fragment{Use::Fragment,{},"Fragment",{},0,25};
    const Action save{Use::Checkpoint,{},"Checkpoint"};
    progress.exploration.checkpoint_index=4;
    CHECK_FALSE(mission.reveal_route());
    CHECK_FALSE(mission.allowed(secret));
    CHECK(mission.apply(card,player)==Reply::Denied);
    CHECK(mission.apply(relay,player)==Reply::Granted);
    CHECK(mission.reveal_route());
    CHECK(mission.allowed(secret));
    CHECK_FALSE(mission.allowed(chamber));
    CHECK(mission.apply(card,player)==Reply::Granted);
    CHECK(mission.allowed(chamber));
    CHECK(mission.apply(fragment,player)==Reply::Granted);
    CHECK(mission.apply(save,player,false)==Reply::Denied);
    const auto loaded=parse_progress(serialize_progress(progress));
    REQUIRE(loaded);
    CHECK(loaded->expedition.signal==SignalStage::ReturnFragment);
    CHECK(loaded->exploration.respawn().y==-4);
    CHECK(loaded->expedition.taken(24));
    const auto legacy=parse_progress("ECHO_PROGRESS_2 0 0 0 0 0 0 1 0 2");
    REQUIRE(legacy);
    CHECK(legacy->expedition.signal==SignalStage::Trace);
    CHECK(legacy->expedition.nexus==NexusStage::ReturnModule);
    CHECK(mission.apply(save,player)==Reply::Complete);
    CHECK(mission.signal==SignalStage::Complete);
    CHECK(mission.mission==Mission::FindCard);
    CHECK(mission.nexus==NexusStage::ReachRelay);
    CHECK(mission.recovered==1);
}
} // namespace
