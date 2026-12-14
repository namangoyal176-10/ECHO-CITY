#include "interiors.h"
#include "security.h"

#include <algorithm>
#include <cmath>
#include <doctest/doctest.h>

namespace {
using namespace echo;
using namespace lam::three;

constexpr Bounds ground{{-14,-1,-14},{14,0,14}};
constexpr Bounds wall{{-.38f,0,-3.45f},{.38f,3.0f,3.45f}};
constexpr Bounds area{{-9.9f,-.1f,-9.9f},{9.9f,2,9.9f}};
constexpr float tick=.05f;

Robot guard(Vec3 start={}) {
    Robot r;
    r.position=r.home=start;
    r.patrol={start,start+Vec3{0,0,-3},start+Vec3{3,0,-3},start+Vec3{3,0,0}};
    r.patrol_index=1;
    r.yaw=0;
    return r;
}
} // namespace

TEST_CASE("patrol leaves the post on a supported ground floor") {
    constexpr std::array solids{ground};
    Navigation grid;
    grid.bake(area,0,profile(RobotKind::Sentinel),solids,false);
    auto r=guard();
    NoiseField sound;
    bool patrolled=false;
    for (int i=0;i<45;++i) {
        update_robot(r,grid,{{0,5,0}},sound,solids,tick,tick);
        patrolled|=r.behavior==Behavior::Patrol;
    }
    CHECK(patrolled);
    CHECK(r.position.z < -1.f);
    CHECK(r.position.y==0);
}

TEST_CASE("walls, cones, elevation and crouch affect sight") {
    auto r=guard({0,0,4});
    CHECK(sees(r,{{0,0,-4}},{}));
    CHECK_FALSE(sees(r,{{0,0,-4}},std::span(&wall,1)));
    CHECK_FALSE(sees(r,{{0,0,10}},{}));
    CHECK_FALSE(sees(r,{{0,3,0}},{}));
    CHECK(sees(r,{{0,0,-6}},{}));
    CHECK_FALSE(sees(r,{{0,0,-6},true},{}));

    r.kind=RobotKind::Watcher;
    r.position={0,3.45f,3};
    CHECK(sees(r,{{0,0,-4}},{}));
    CHECK_FALSE(sees(r,{{0,0,-14}},{}));
}

TEST_CASE("sprinting propagates farther than crouching and walls muffle noise") {
    NoiseField field;
    field.emit({0,0,-3},NoiseKind::Crouch);
    CHECK_FALSE(field.hear({0,1,3},{}));
    field.emit({0,0,-3},NoiseKind::Sprint);
    CHECK(field.hear({0,1,3},{}));
    CHECK_FALSE(field.hear({0,1,3},std::span(&wall,1)));
    field.step(.56f);
    CHECK_FALSE(field.recent());
    CHECK_FALSE(field.hear({0,1,3},{}));
    constexpr std::array solids{ground};
    Navigation n;
    n.bake(area,0,profile(RobotKind::Sentinel),solids,false);
    auto r=guard();
    field.emit({2,0,4},NoiseKind::Sprint);
    update_robot(r,n,{{5,3,5}},field,solids,tick,tick);
    CHECK(r.behavior==Behavior::Suspicious);
    for (int i=0;i<10;++i) {
        field.step(tick);
        update_robot(r,n,{{5,3,5}},field,solids,tick,tick);
    }
    CHECK(r.behavior==Behavior::Investigate);
}

TEST_CASE("the route graph goes around solid geometry and contains its supported floor") {
    constexpr std::array solids{ground,wall};
    Navigation grid;
    const auto spec=profile(RobotKind::Sentinel);
    grid.bake(area,0,spec,solids,false);
    std::array<Vec3,96> route;
    const auto count=grid.route({-5,0,0},{5,0,0},route);
    REQUIRE(count>13);
    float z=0;
    for (std::size_t i=1;i<count;++i) {
        z=std::max(z,std::abs(route[i].z));
        CHECK(travel_clear(route[i-1],route[i],spec,solids));
    }
    CHECK(z>3.45f);
    CHECK(route[count-1].x>4);
    CHECK_FALSE(grid.contains({20,0,0}));
    Navigation over_void;
    over_void.bake(area,0,spec,std::span<const Bounds>{},false);
    CHECK_FALSE(over_void.snap({}));
}

TEST_CASE("alert, pursuit, loss of sight, search and return are finite states") {
    constexpr std::array solids{ground};
    Navigation n;
    n.bake(area,0,profile(RobotKind::Sentinel),solids,false);
    auto r=guard();
    NoiseField field;
    bool alarm=false,chase=false;
    for (int i=0;i<40;++i) {
        const auto e=update_robot(r,n,{{0,0,-7}},field,solids,tick,tick);
        alarm|=e.raised_alarm;
        chase|=r.behavior==Behavior::Chase;
    }
    REQUIRE(alarm);
    CHECK(chase);
    CHECK(r.position.z<-.5f);
    auto neighbor=guard({4,0,-2});
    receive_alert(neighbor,r.last_known);
    CHECK(neighbor.behavior==Behavior::Investigate);
    CHECK(neighbor.last_known.z==r.last_known.z);
    bool searched=false,returned=false;
    for (int i=0;i<180;++i) {
        update_robot(r,n,{{0,6,-7}},field,solids,tick,tick);
        searched|=r.behavior==Behavior::Search;
        returned|=r.behavior==Behavior::Return;
    }
    CHECK(searched);
    CHECK(returned);
    CHECK(detection(r)==Detection::Hidden);
    highlight_robot(r,2.f);
    CHECK(r.outlined==2.f);
}

TEST_CASE("Hunter warns, rechecks reach, respects cooldown, and damage recovers at a checkpoint") {
    constexpr std::array solids{ground};
    Navigation n;
    n.bake(area,0,profile(RobotKind::Hunter),solids,false);
    auto r=guard();
    r.kind=RobotKind::Hunter;
    r.behavior=Behavior::Chase;
    r.awareness=1;
    NoiseField field;
    int warnings=0,hits=0,last=-200;
    OperatorState suit;
    for (int i=0;i<100;++i) {
        const auto event=update_robot(r,n,{{0,0,-1}},field,solids,tick,tick);
        warnings+=event.warned;
        if (event.damage>0) {
            CHECK(i>=18);
            CHECK(static_cast<float>(i-last)*tick>=profile(RobotKind::Hunter).cooldown);
            last=i;
            ++hits;
            CHECK(apply_damage(suit,{event.damage}));
        }
    }
    CHECK(warnings>=2);
    CHECK(hits==2);
    CHECK(suit.health==40);
    REQUIRE(apply_damage(suit,{45}));
    CharacterBody body{{0,0,-1}};
    const auto recovered=update_operator(suit,body,{}, {},0,tick,solids,{1,0,7});
    CHECK(recovered.respawned);
    CHECK(body.feet.z==7);
    CHECK(suit.health==100);

    r=guard();
    r.kind=RobotKind::Hunter;
    r.behavior=Behavior::Chase;
    r.awareness=1;
    REQUIRE(update_robot(r,n,{{0,0,-.9f}},field,solids,tick,tick).warned);
    for (int i=0;i<25;++i)
        CHECK(update_robot(r,n,{{0,0,-8}},field,solids,tick,tick).damage==0);
}

TEST_CASE("Silent Infiltration is independently saved and requires breaking contact") {
    Progress progress;
    const Action module{Use::Nexus,{},"NEXUS",{},0,2};
    const Action checkpoint_action{Use::Checkpoint,{},"Checkpoint"};
    OperatorState suit;
    CHECK(progress.expedition.apply(module,suit)==Reply::Denied);
    REQUIRE(progress.expedition.enter_relay({58,0,-35}));
    CHECK(progress.expedition.apply(module,suit,false)==Reply::Denied);
    REQUIRE(progress.expedition.apply(module,suit)==Reply::Granted);
    CHECK(progress.expedition.apply(checkpoint_action,suit,false)==Reply::Denied);
    REQUIRE(progress.expedition.apply(checkpoint_action,suit)==Reply::Complete);
    CHECK(progress.expedition.nexus==NexusStage::Complete);
    CHECK(progress.expedition.mission==Mission::FindCard);
    const auto restored=parse_progress(serialize_progress(progress));
    REQUIRE(restored);
    CHECK(restored->expedition.nexus==NexusStage::Complete);
    const auto older=parse_progress("ECHO_PROGRESS_1 1 0 1 0 0 0 1 0\n");
    REQUIRE(older);
    CHECK(older->expedition.has_card());
    CHECK(older->expedition.nexus==NexusStage::ReachRelay);
}
