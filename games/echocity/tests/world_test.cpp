#include "audio_model.h"
#include "city.h"
#include "crew.h"
#include "echo_vision.h"
#include "gameplay.h"
#include "journal.h"

#include <algorithm>
#include <cmath>

#include <doctest/doctest.h>
#include <lam/core/app.h>

namespace {
using namespace echo;
using namespace lam::three;

struct Fixture {
    lam::App app;
    Renderer renderer;
    City city;
    explicit Fixture(bool practice=false,bool expanded=false) {
        app.register_component<Transform3D>().register_component<MeshInstance>();
        city=build_city(app.main_world(),make_art(renderer,false),practice,expanded);
    }
};

bool walk(CharacterBody &body,Vec3 target,std::span<const Bounds> solids) {
    constexpr CharacterSettings settings{.step_height=.31f};
    for (int i=0;i<1800;++i) {
        const Vec3 next=target-body.feet;
        if (std::hypot(next.x,next.z)<.14f && std::abs(next.y)<.14f && body.grounded) return true;
        const Vec3 direction=normalized({next.x,0,next.z});
        step_character(body,settings,{.right=direction.x,.forward=-direction.z},0,1.f/60,solids);
    }
    MESSAGE("Route stalled at ",body.feet.x,", ",body.feet.y,", ",body.feet.z);
    return false;
}

TEST_CASE("Meridian and Helix showcase dress the existing routes and keep critical space clear") {
    Fixture showcase(false,true);
    const auto &city=showcase.city;
    auto find=[&](std::string_view label) { return std::ranges::find(city.actions,label,&Action::label); };
    const auto terminal=find("Read Meridian service relay");
    REQUIRE(terminal!=city.actions.end());
    CHECK(terminal->kind==Use::Terminal);
    const auto cache=find("Salvage Helix reserve cell");
    REQUIRE(cache!=city.actions.end());
    CHECK(locate_interior(cache->point).building==1);
    CHECK(cache->kind==Use::Energy);
    CharacterBody street{{1.52f,-.01f,15.7f}};
    CHECK(walk(street,{1.52f,-.01f,1.70f},city.solids));
    CharacterBody lobby{{34,.08f,47.2f}};
    CHECK(walk(lobby,{34,.08f,36.5f},city.solids));
    Fixture practice(true);
    CHECK(std::ranges::find(practice.city.actions,"Salvage Helix reserve cell",&Action::label)==practice.city.actions.end());
}

TEST_CASE("district grid retains boundary walls without duplicating spanning colliders") {
    Fixture world;
    CHECK(surface_area==4.f*step1d_area);
    CHECK(world.city.vehicles>=7);
    CHECK(world.city.doors.size()>3);
    CollisionGrid::Query cache;
    const auto clipped=world.city.collision.query({80,0,-40},4,cache);
    REQUIRE(clipped.size()<world.city.solids.size()/3);
    CharacterBody walker{{80,0,-40}};
    for (int i=0;i<120;++i) step_character(walker,{}, {.right=1},0,1.f/60,clipped);
    CHECK(walker.feet.x==doctest::Approx(district_limits.max.x-.32f));
    CHECK(walker.grounded);
}

TEST_CASE("Helix showcase enters and exits the expanded city through real door colliders") {
    Fixture fixture(false,true);
    const auto &city=fixture.city;
    std::vector<Bounds> solids=city.solids;
    for (const auto &door:city.doors) solids.push_back(door.motion.collider());
    CharacterBody raven{{34,-.01f,30.8f}};
    const auto main=select_action(city.actions,{},raven.feet,3.14159265f,solids);
    REQUIRE(main);
    CHECK(city.actions[*main].label=="Main entrance");
    auto entrance=city.doors[city.actions[*main].target].motion;
    REQUIRE(entrance.toggle(raven.feet));
    for (int tick=0;tick<40;++tick) entrance.step(1.f/60,raven.feet);
    REQUIRE(entrance.opening==1.f);
    const auto entrance_index=city.solids.size()+city.actions[*main].target;
    solids[entrance_index]=entrance.collider();
    REQUIRE(walk(raven,{34,ground_level,34.0f},solids));
    CHECK(locate_interior(raven.feet).indoors);
    REQUIRE(walk(raven,{34,ground_level,48.9f},solids));
    const auto rear=select_action(city.actions,{},raven.feet,3.14159265f,solids);
    REQUIRE(rear);
    REQUIRE(city.actions[*rear].label=="Emergency exit");
    auto exit=city.doors[city.actions[*rear].target].motion;
    REQUIRE(exit.toggle(raven.feet));
    for (int tick=0;tick<40;++tick) exit.step(1.f/60,raven.feet);
    REQUIRE(exit.opening==1.f);
    solids[city.solids.size()+city.actions[*rear].target]=exit.collider();
    REQUIRE(walk(raven,{34,-.01f,51.6f},solids));
    CHECK_FALSE(locate_interior(raven.feet).indoors);
    REQUIRE(walk(raven,{34,ground_level,47.2f},solids));
    REQUIRE(walk(raven,{34,ground_level,33.1f},solids));
    REQUIRE(walk(raven,{34,-.01f,30.8f},solids));
    CHECK_FALSE(locate_interior(raven.feet).indoors);
}

TEST_CASE("metro descent, tunnel and staircase exit are physically traversable") {
    Fixture world;
    auto solid=world.city.solids;
    for (auto &door:world.city.doors) {
        door.motion.open=true;
        door.motion.opening=1;
        CHECK(door.motion.collider().min.y==door.motion.collider().max.y);
    }
    CharacterBody body{{18,-.01f,42}};
    REQUIRE(walk(body,{18,-4,58},solid));
    REQUIRE(walk(body,{18,-4,65.1f},solid));
    REQUIRE(walk(body,{43,-4,65.1f},solid));
    CHECK(audio_zone(body.feet)==Zone::Metro);
    CHECK(surface_at(body.feet)==Surface::Metal);
    REQUIRE(walk(body,{18,-4,65.1f},solid));
    REQUIRE(walk(body,{18,-.01f,42},solid));
}

TEST_CASE("Skydeck stairs and Glass Exchange secret connect to street-level geometry") {
    Fixture world;
    CharacterBody rooftop{{53.7f,-.01f,-6}};
    REQUIRE(walk(rooftop,{53.7f,5.04f,12},world.city.solids));
    CHECK(audio_zone(rooftop.feet)==Zone::Rooftop);
    CharacterBody skydeck_ramp{{60.25f,-.01f,47}};
    REQUIRE(walk(skydeck_ramp,{60.25f,5.04f,22},world.city.solids));
    CharacterBody ramp{{71,-.01f,-9}};
    REQUIRE(walk(ramp,{71,1.2f,-2},world.city.solids));
    CharacterBody exchange{{-73.45f,-.01f,-4}};
    REQUIRE(walk(exchange,{-73.45f,4.20f,10},world.city.solids));
    CHECK(location_name(exchange.feet)=="Exchange Roof");
    Exploration survey;
    CHECK(survey.visit(rooftop.feet));
    CHECK(survey.checkpoint_index==5);
    CharacterBody inside{{-60.9f,-.01f,6.1f}};
    REQUIRE(walk(inside,{-60.9f,.025f,13},world.city.solids));
    REQUIRE(walk(inside,{-70,.025f,13},world.city.solids));
    REQUIRE(walk(inside,{-70,.025f,18},world.city.solids));
    CHECK(survey.visit(inside.feet));
    CHECK(survey.known(6));
    CHECK(survey.checkpoint_index==5);
}

TEST_CASE("exploration updates checkpoints and a door refuses to close on Raven") {
    Exploration survey;
    CHECK(survey.visit(checkpoint));
    CHECK_FALSE(survey.visit(checkpoint));
    for (std::size_t i=1;i<5;++i) CHECK(survey.visit(landmarks[i].location));
    CHECK(survey.complete());
    CHECK(survey.checkpoint_index==4);
    OperatorState operator_state;
    CharacterBody falling{{100,-13,10}};
    auto recovery=update_operator(operator_state,falling,{}, {},0,1.f/60,{},survey.respawn());
    CHECK(recovery.respawned);
    CHECK(falling.feet.z==landmarks[4].respawn.z);

    Door door{{{-1,0,-.1f},{1,2.3f,.1f}},1,true};
    CHECK_FALSE(door.toggle({6,0,0}));
    REQUIRE(door.toggle({0,0,0}));
    door.step(1,{0,0,0});
    CHECK(door.open);
    CHECK(door.opening==1);
}

TEST_CASE("stereo attenuation, volume controls and environmental crossfade are bounded") {
    const Stereo right=spatial_gain({7,0,0},{},0,32);
    const Stereo left=spatial_gain({-7,0,0},{},0,32);
    CHECK(right.right>right.left);
    CHECK(left.left>left.right);
    CHECK(right.right==doctest::Approx(left.left));
    CHECK(spatial_gain({25,0,0},{},0,32).right<right.right);
    CHECK(spatial_gain({32,0,0},{},0,32).right==0);
    AudioSettings settings;
    const float original_master=settings.master;
    settings.adjust(AudioBus::Music,3);
    settings.adjust(AudioBus::Effects,-3);
    CHECK(settings.music==1);
    CHECK(settings.effects==0);
    CHECK(settings.master==original_master);
    ZoneBlend rooms;
    rooms.step(Zone::Metro,.1f);
    CHECK(rooms.weights[0]>rooms.weights[1]);
    rooms.step(Zone::Metro,5.f);
    CHECK(rooms.weights[1]>.99f);
    CHECK(rooms.weights[0]+rooms.weights[1]==doctest::Approx(1.f));
    CHECK(compass(0)=="N");
}
}

TEST_CASE("all five facilities have connected entry, exit and upper floors") {
    Fixture world;
    CHECK(world.city.interior_rooms==22);
    CHECK(world.city.interior_floors==11);
    CHECK(world.city.interior_stairs==11);
    REQUIRE(world.city.lifts.size()==2);
    for (std::size_t i=0;i<building_plans.size();++i) {
        const auto &plan=building_plans[i];
        const float f=plan.center.z-plan.depth*.5f;
        const float r=plan.center.x+plan.width*.5f;
        CAPTURE(plan.name);
        CharacterBody visitor{{plan.center.x,-.01f,f-.95f}};
        REQUIRE(walk(visitor,{plan.center.x,ground_level,f+2.3f},world.city.solids));
        CHECK(locate_interior(visitor.feet).building==static_cast<int>(i));
        REQUIRE(walk(visitor,{plan.center.x,-.01f,f-1.0f},world.city.solids));
        CharacterBody climber{{r+2.12f,-.01f,f-2.7f}};
        REQUIRE(walk(climber,{r+2.12f,upper_level,f+7.15f},world.city.solids));
        REQUIRE(walk(climber,{r-.80f,upper_level,f+7.15f},world.city.solids));
        CHECK(locate_interior(climber.feet).floor==1);
        REQUIRE(walk(climber,{r+2.12f,upper_level,f+7.15f},world.city.solids));
        REQUIRE(walk(climber,{r+2.12f,roof_level,f+16.90f},world.city.solids));
        REQUIRE(walk(climber,{r-.80f,roof_level,f+16.90f},world.city.solids));
        CHECK(locate_interior(climber.feet).floor==2);
        CharacterBody exit{{plan.center.x,ground_level,plan.center.z+plan.depth*.5f-.89f}};
        REQUIRE(walk(exit,{plan.center.x,-.01f,plan.center.z+plan.depth*.5f+1.2f},world.city.solids));
    }
}

TEST_CASE("Aster mission uses actual card, locked archive, data and checkpoint objects") {
    Fixture world;
    auto &city=world.city;
    const auto find=[&](Use use,bool restricted=false)->const Action & {
        const auto it=std::ranges::find_if(city.actions,[&](const Action &action) {
            return action.kind==use && (use!=Use::Door || action.restricted==restricted);
        });
        REQUIRE(it!=city.actions.end());
        return *it;
    };
    const auto &card=find(Use::Card);
    const auto &archive=find(Use::Door,true);
    const auto &data=find(Use::Data);
    const auto &checkpoint_action=find(Use::Checkpoint);
    Expedition mission;
    OperatorState state;
    const auto barrier=city.doors[archive.target].motion.collider();
    auto locked=city.solids;
    locked.push_back(barrier);
    const Vec3 approach{archive.point.x-.85f,ground_level,archive.point.z};
    CharacterBody body{approach};
    for (int i=0;i<110;++i) step_character(body,{}, {.right=1},0,1.f/60,locked);
    CHECK(body.feet.x<archive.point.x-.30f);
    CHECK_FALSE(mission.allowed(archive));
    CHECK(mission.apply(data,state)==Reply::Denied);
    CHECK(select_action(std::span(&card,1),mission,card.point+Vec3{.5f,-card.point.y+.08f,0},0,city.solids)==0);
    CHECK(mission.apply(card,state)==Reply::Granted);
    CHECK(mission.allowed(archive));
    CHECK(mission.apply(card,state)==Reply::None);
    REQUIRE(walk(body,{archive.point.x+.87f,ground_level,archive.point.z},city.solids));
    CHECK(mission.apply(data,state)==Reply::Granted);
    CHECK(mission.has_data());
    CHECK(mission.apply(checkpoint_action,state)==Reply::Complete);
    CHECK(mission.mission==Mission::Complete);
    CHECK(mission.recovered==1);
    CHECK(mission.apply(checkpoint_action,state)==Reply::Checkpoint);
}

TEST_CASE("lift carries a rider between actual floor heights and locks moving landing gates") {
    Fixture world;
    for (auto &fixture:world.city.lifts) {
        auto &lift=fixture.motion;
        CHECK(lift.at(0));
        CHECK_FALSE(lift.depart({0,0,0}));
        const auto mid=(lift.shaft.min+lift.shaft.max)*.5f;
        CharacterBody rider{{mid.x,ground_level,mid.z},{},true};
        REQUIRE(lift.depart(rider.feet));
        CHECK(lift.moving());
        CHECK_FALSE(lift.request(0));
        CHECK(lift.landing_gate(0).max.y>ground_level+2);
        for (int i=0;i<150;++i) {
            lift.step(1.f/60,rider);
            const std::array floor{lift.deck()};
            step_character(rider,{}, {},0,1.f/60,floor);
        }
        REQUIRE(lift.at(1));
        CHECK(rider.feet.y==doctest::Approx(upper_level));
        CHECK(rider.grounded);
        auto landing_solids=world.city.solids;
        landing_solids.push_back(lift.deck());
        CharacterBody passenger=rider;
        REQUIRE(walk(passenger,{lift.shaft.max.x+1.0f,upper_level,mid.z},landing_solids));
        CHECK(locate_interior(passenger.feet).floor==1);
        REQUIRE(lift.depart(rider.feet));
        for (int i=0;i<150;++i) lift.step(1.f/60,rider);
        CHECK(lift.at(0));
        CHECK(rider.feet.y==doctest::Approx(ground_level));
    }
}

TEST_CASE("Aster basement can be entered and left via the maintenance stairs") {
    Fixture world;
    CharacterBody traveler{{-39.95f,ground_level,-58.75f}};
    REQUIRE(walk(traveler,{-39.95f,basement_level,-47.0f},world.city.solids));
    CHECK(locate_interior(traveler.feet).floor==-1);
    REQUIRE(walk(traveler,{-39.95f,ground_level,-58.75f},world.city.solids));
}

TEST_CASE("inventory, checkpoint and discovery persist through a validated round trip") {
    Progress progress;
    OperatorState body;
    const Action health{Use::Health,{},"Medkit",{},0,9};
    const Action energy{Use::Energy,{},"Cell",{},0,10};
    CHECK(progress.expedition.apply(health,body)==Reply::Pickup);
    CHECK(progress.expedition.apply(energy,body)==Reply::Pickup);
    CHECK_FALSE(progress.expedition.consume(Use::Health,body));
    body.health=20;
    CHECK(progress.expedition.consume(Use::Health,body));
    CHECK(body.health==65);
    body.energy=4;
    body.exhausted=true;
    CHECK(progress.expedition.consume(Use::Energy,body));
    CHECK(body.energy==69);
    CHECK_FALSE(body.exhausted);
    progress.expedition.visit({2,0,true});
    CHECK(progress.exploration.visit(landmarks[4].location));
    const auto restored=parse_progress(serialize_progress(progress));
    REQUIRE(restored.has_value());
    CHECK(restored->expedition.taken(9));
    CHECK(restored->expedition.visited(2));
    CHECK(restored->exploration.known(4));
    CHECK(restored->exploration.checkpoint_index==4);
    CHECK_FALSE(parse_progress("ECHO_PROGRESS_1 0 0 99 0 0 0 0 0"));
}

TEST_CASE("indoor bed attenuation transitions smoothly and restores outdoors") {
    ZoneBlend blend;
    blend.shelter(true,.1f);
    CHECK(blend.indoor>0);
    CHECK(blend.indoor<.30f);
    blend.shelter(true,2.f);
    CHECK(blend.indoor>.95f);
    blend.shelter(false,.1f);
    CHECK(blend.indoor>.70f);
    blend.shelter(false,2.f);
    CHECK(blend.indoor<.03f);
}

TEST_CASE("the live roster spawns on supported patrol geometry and the NEXUS room connects to Relay Freight") {
    Fixture world(false,true);
    SecurityCrew crew;
    crew.create(world.app.main_world(),world.city,make_art(world.renderer,false),false);
    std::array<unsigned,4> count{};
    for (const auto &robot:crew.roster()) {
        ++count[static_cast<unsigned>(robot.kind)];
        INFO(static_cast<int>(robot.kind),robot.position.x,robot.position.z);
        CHECK(travel_clear(robot.position,robot.position,profile(robot.kind),world.city.solids));
        CHECK(std::hypot(robot.patrol[1].x-robot.home.x,robot.patrol[1].z-robot.home.z) > .5f);
    }
    CHECK(count[0]==7);
    CHECK(count[1]==3);
    CHECK(count[2]==1);
    CHECK(count[3]==1);
    std::array<std::size_t,SecurityCrew::population> ids{};
    CHECK(crew.nearby({62,0,-39},27,ids)>=4);
    Soundscape silent;
    const auto &hunter=*std::ranges::find_if(crew.roster(),[](const Robot &r){return r.kind==RobotKind::Hunter;});
    const auto start=hunter.position;
    for (int i=0;i<300;++i) crew.step(world.city,{{61,6,-41}},1.f/60.f,silent);
    CHECK(std::hypot(hunter.position.x-start.x,hunter.position.z-start.z)>.60f);
    CHECK(hunter.position.y==doctest::Approx(ground_level));
    const auto module=std::ranges::find_if(world.city.actions,[](const Action &a){return a.kind==Use::Nexus;});
    const auto gate=std::ranges::find_if(world.city.actions,[](const Action &a){return a.nexus_access;});
    REQUIRE(module!=world.city.actions.end());
    REQUIRE(gate!=world.city.actions.end());
    CHECK(locate_interior(module->point).building==3);
    auto solid=world.city.solids;
    solid.push_back(world.city.doors[gate->target].motion.collider());
    CharacterBody raven{{gate->point.x-.83f,ground_level,gate->point.z}};
    for (int i=0;i<95;++i) step_character(raven,{}, {.right=1},0,1.f/60,solid);
    CHECK(raven.feet.x<gate->point.x-.3f);
    solid.pop_back();
    REQUIRE(walk(raven,{gate->point.x+1.08f,ground_level,gate->point.z},solid));
    REQUIRE(walk(raven,{module->point.x,ground_level,module->point.z+.6f},solid));
}

TEST_CASE("Rainline branch is physically gated and its scan unlocks a complete underground route") {
    Fixture world;
    Expedition expedition;
    OperatorState player;
    const auto find=[&](Use use) -> const Action & {
        const auto action=std::ranges::find(world.city.actions,use,&Action::kind);
        REQUIRE(action!=world.city.actions.end());
        return *action;
    };
    const auto gate=[&](unsigned level) -> const Action & {
        const auto action=std::ranges::find(world.city.actions,level,&Action::signal_gate);
        REQUIRE(action!=world.city.actions.end());
        return *action;
    };
    const auto &relay=find(Use::SignalRelay);
    const auto &card=find(Use::SignalCard);
    const auto &fragment=find(Use::Fragment);
    const auto &route=gate(1);
    const auto &archive=gate(2);
    CharacterBody raven{{35.5f,-4.f,65.2f}};
    const auto &ground=world.city.solids;
    REQUIRE(walk(raven,{38.5f,-4,66.6f},ground));
    CHECK(expedition.apply(relay,player)==Reply::Granted);
    ScanIndex index;
    index.build(world.city.actions);
    EchoVision vision;
    REQUIRE(vision.activate(player,raven.feet+Vec3{0,.91f,0})==EchoResult::Activated);
    index.reveal(vision,world.city.actions,expedition,25);
    vision.step(EchoVision::sweep_seconds);
    CHECK(std::ranges::any_of(vision.hits(),[&](const ScanHit &hit) {
        return hit.kind==ScanKind::Secret && vision.reached(hit);
    }));
    REQUIRE(expedition.reveal_route());
    REQUIRE(expedition.allowed(route));
    auto solids=ground;
    solids.push_back(world.city.doors[route.target].motion.collider());
    REQUIRE(walk(raven,{43.8f,-4,67.8f},solids));
    for (int i=0;i<100;++i) step_character(raven,{}, {.forward=-1},0,1.f/60,solids);
    CHECK(raven.feet.z<68.3f);
    solids.pop_back();
    solids.push_back(world.city.doors[archive.target].motion.collider());
    REQUIRE(walk(raven,{43.8f,-4,72.5f},solids));
    REQUIRE(walk(raven,{42.2f,-4,74.6f},solids));
    const auto chosen=select_action(world.city.actions,expedition,raven.feet,3.14159f,solids);
    REQUIRE(chosen);
    CHECK(world.city.actions[*chosen].kind==Use::SignalCard);
    CHECK(expedition.apply(card,player)==Reply::Granted);
    REQUIRE(expedition.allowed(archive));
    solids.pop_back();
    REQUIRE(walk(raven,{44.5f,-4,73.1f},solids));
    REQUIRE(walk(raven,{52.f,-4,73.1f},solids));
    REQUIRE(walk(raven,{54.1f,-4,74.45f},solids));
    CHECK(expedition.apply(fragment,player)==Reply::Granted);
    REQUIRE(walk(raven,{50.1f,-4,73.1f},solids));
    REQUIRE(walk(raven,{44.f,-4,73.1f},solids));
    REQUIRE(walk(raven,{43.8f,-4,66.1f},solids));
    const Action delivery{Use::Checkpoint,landmarks[4].respawn,"Metro concourse"};
    CHECK(expedition.apply(delivery,player)==Reply::Complete);
    CHECK(expedition.signal==SignalStage::Complete);
}

TEST_CASE("Isolated practice geometry supports Helix lift, one Sentinel and a complete archive delivery") {
    Fixture fixture(true);
    const auto &city=fixture.city;
    CHECK(city.practice);
    CHECK(city.buildings==1);
    REQUIRE(city.lifts.size()==1);
    auto card=std::ranges::find(city.actions,Use::Card,&Action::kind);
    auto module=std::ranges::find(city.actions,Use::Data,&Action::kind);
    auto checkpoint_action=std::ranges::find(city.actions,Use::Checkpoint,&Action::kind);
    auto door=std::ranges::find_if(city.actions,[](const Action &action){return action.kind==Use::Door && action.restricted;});
    REQUIRE(card!=city.actions.end());
    REQUIRE(module!=city.actions.end());
    REQUIRE(checkpoint_action!=city.actions.end());
    REQUIRE(door!=city.actions.end());
    Expedition expedition;
    OperatorState player;
    CHECK_FALSE(expedition.allowed(*door));
    CharacterBody walker{practice_checkpoint};
    REQUIRE(walk(walker,{38,0,57},city.solids));
    REQUIRE(walk(walker,{44,0,58.5f},city.solids));
    auto blocked=city.solids;
    auto panel=city.doors[door->target].motion;
    blocked.push_back(panel.collider());
    for (int tick=0;tick<90;++tick)
        step_character(walker,{}, {.forward=-1},0,1.f/60,blocked);
    CHECK(walker.feet.z<59.4f);
    CHECK(expedition.apply(*card,player)==Reply::Granted);
    CHECK(expedition.allowed(*door));
    const auto use=select_action(city.actions,expedition,walker.feet,3.14159f,city.solids);
    REQUIRE(use);
    CHECK(city.actions[*use].kind==Use::Door);
    panel.open=true;
    for (int tick=0;tick<60;++tick) panel.step(1.f/60,walker.feet);
    CHECK(panel.opening==1.f);
    blocked.back()=panel.collider();
    REQUIRE(walk(walker,{44,0,60.7f},blocked));
    CHECK(expedition.apply(*module,player)==Reply::Granted);
    CHECK(expedition.apply(*checkpoint_action,player)==Reply::Complete);
    SecurityCrew crew;
    crew.create(fixture.app.main_world(),city,make_art(fixture.renderer,false),false);
    std::array<std::size_t,SecurityCrew::population> ids{};
    REQUIRE(crew.nearby({34,0,40},100,ids)==1);
    CHECK(crew.roster()[ids[0]].kind==RobotKind::Sentinel);
}

TEST_CASE("outer districts stream across seams and retire ECS entities") {
    Fixture fixture(false,true);
    auto &world=fixture.app.main_world();
    auto &city=fixture.city;
    CHECK(std::ranges::none_of(city.chunks, &CityChunk::resident));
    stream_city(world,city,city_districts[0].center);
    REQUIRE(city.chunks[0].resident);
    REQUIRE_FALSE(city.chunks[7].resident);
    const auto first=city.chunks[0].meshes.front();
    CHECK(world.alive(first));
    stream_city(world,city,city_districts[7].center);
    CHECK_FALSE(world.alive(first));
    REQUIRE(city.chunks[7].resident);
    stream_city(world,city,city_districts[0].center);
    CHECK(world.alive(city.chunks[0].meshes.front()));
    CHECK_FALSE(world.alive(first));

    CharacterBody visitor{{78,-.01f,-16}};
    CollisionGrid::Query query;
    const auto seam=city.collision.query(visitor.feet,12,query);
    REQUIRE(walk(visitor,{90,-.01f,-16},seam));
    CHECK(district_at(visitor.feet)==4);
}

TEST_CASE("new facilities have traversable entrances, emergency exits and roof stairs") {
    Fixture fixture(false,true);
    for (std::size_t i=0;i<city_districts.size();++i) {
        if (i==6) continue;
        const auto &district=city_districts[i];
        CAPTURE(district.name);
        const auto p=district.center+district.local_entrance;
        CharacterBody visitor{p+Vec3{0,-.01f,-2}};
        REQUIRE(walk(visitor,p+Vec3{0,-.01f,4},fixture.city.solids));
        CHECK(expansion_shelter(visitor.feet));
        REQUIRE(walk(visitor,p+Vec3{0,-.01f,26},fixture.city.solids));
        CHECK_FALSE(expansion_shelter(visitor.feet));
    }
    const auto p=city_districts[0].center+city_districts[0].local_entrance;
    CharacterBody climber{p+Vec3{11.48f,-.01f,1}};
    REQUIRE(walk(climber,p+Vec3{11.48f,4,18},fixture.city.solids));
    REQUIRE(walk(climber,p+Vec3{8.4f,4,18},fixture.city.solids));
}

TEST_CASE("South Rainline connects both surface staircases through the shelter") {
    Fixture fixture(false,true);
    const auto p=city_districts[6].center;
    CharacterBody runner{p+Vec3{28,-.01f,1}};
    REQUIRE(walk(runner,p+Vec3{28,-4,29},fixture.city.solids));
    CHECK(expansion_shelter(runner.feet));
    REQUIRE(walk(runner,p+Vec3{28,-4,45},fixture.city.solids));
    REQUIRE(walk(runner,p+Vec3{28,-.01f,61},fixture.city.solids));
}

TEST_CASE("district rewards, access, and Echo discoveries persist without repeat pickups") {
    Fixture fixture(false,true);
    const auto &city=fixture.city;
    const auto find=[&](auto predicate)->const Action & {
        const auto action=std::ranges::find_if(city.actions,predicate);
        REQUIRE(action!=city.actions.end());
        return *action;
    };
    const auto &card=find([](const Action &a){ return a.kind==Use::DistrictCard; });
    const auto &records=find([](const Action &a){ return a.required_token==quarantine_card; });
    Progress progress;
    OperatorState player;
    CHECK_FALSE(progress.expedition.allowed(records));
    CHECK(progress.expedition.apply(card,player)==Reply::Pickup);
    CHECK(progress.expedition.apply(card,player)==Reply::None);
    CHECK(progress.expedition.allowed(records));
    const Vec3 approach{records.point.x,-.01f,records.point.z-2.1f};
    CharacterBody archive_runner{approach};
    auto locked=city.solids;
    locked.push_back(city.doors[records.target].motion.closed);
    for (int i=0;i<65;++i) step_character(archive_runner,{}, {.forward=-1},0,1.f/60,locked);
    CHECK(archive_runner.feet.z<records.point.z);
    REQUIRE(walk(archive_runner,{records.point.x,-.01f,records.point.z+3.35f},city.solids));
    CHECK(progress.expedition.mission==Mission::FindCard);
    const auto &gate=find([](const Action &a){ return a.discover_site==shelter_index; });
    CHECK_FALSE(progress.expedition.allowed(gate));
    ScanIndex scan;
    scan.build(city.actions);
    EchoVision pulse;
    REQUIRE(pulse.activate(player,gate.point+Vec3{0,0,-4})==EchoResult::Activated);
    scan.reveal(pulse,city.actions,progress.expedition,25);
    pulse.step(.80f);
    const auto hit=std::ranges::find_if(pulse.hits(),[&](const ScanHit &item) {
        return item.kind==ScanKind::Secret && pulse.reached(item) && &city.actions[item.id]==&gate;
    });
    REQUIRE(hit!=pulse.hits().end());
    CHECK(discover_echo_site(progress.expedition,progress.exploration,city.actions[hit->id]));
    CHECK_FALSE(discover_echo_site(progress.expedition,progress.exploration,gate));
    CHECK(progress.expedition.allowed(gate));
    REQUIRE(progress.exploration.visit(landmarks[plaza_checkpoint_index].location));
    const auto loaded=parse_progress(serialize_progress(progress));
    REQUIRE(loaded);
    CHECK(loaded->expedition.taken(quarantine_card));
    CHECK(loaded->expedition.allowed(gate));
    CHECK(loaded->exploration.known(shelter_index));
    CHECK(loaded->exploration.checkpoint_index==plaza_checkpoint_index);
    CharacterBody respawn{loaded->exploration.respawn()};
    REQUIRE(walk(respawn,{165.4f,-.01f,188.65f},city.solids));
    CHECK(map_focus(gate.point,true,true,true).center.z==204);
    CHECK(map_focus(gate.point,false,true,false).center.z==gate.point.z);
    CHECK(map_focus(gate.point,true,true,false).span>500);
}

TEST_CASE("facility interiors and road surfaces follow streaming and weather budgets") {
    Fixture fixture(false,true);
    auto &city=fixture.city;
    auto &world=fixture.app.main_world();
    const auto &hospital=city_districts[5];
    const auto entry=hospital.center+hospital.local_entrance;
    stream_city(world,city,hospital.center+Vec3{-72,0,65});
    REQUIRE(city.chunks[5].resident);
    CHECK_FALSE(city.chunks[5].interior_resident);
    stream_city(world,city,entry,Weather::Storm);
    REQUIRE(city.chunks[5].interior_resident);
    REQUIRE(!city.chunks[5].interior.empty());
    const auto furniture=city.chunks[5].interior.front();
    const auto road=city.chunks[5].road_surfaces.front();
    CHECK(world.get<MeshInstance>(road).material.tint.r<65);
    stream_city(world,city,hospital.center+Vec3{-72,0,65});
    CHECK_FALSE(world.alive(furniture));
    CHECK(world.alive(road));
    CHECK(world.get<MeshInstance>(road).material.tint.r==65);
    REQUIRE(city.lifts.size()==4);
    auto &lift=city.lifts.front().motion;
    auto landing=city.solids;
    landing.push_back(lift.deck());
    CharacterBody rider{entry+Vec3{-15.35f,-.01f,6}};
    REQUIRE(walk(rider,entry+Vec3{-18.3f,ground_level,6},landing));
    REQUIRE(lift.depart(rider.feet));
    for (int i=0;i<180;++i) lift.step(1.f/60,rider);
    REQUIRE(lift.at(1));
    CHECK(rider.feet.y==doctest::Approx(upper_level));
    landing.back()=lift.deck();
    REQUIRE(walk(rider,entry+Vec3{-15.35f,upper_level,6},landing));
    REQUIRE(walk(rider,entry+Vec3{-15.35f,4,12.14f},city.solids));
    REQUIRE(walk(rider,entry+Vec3{-11.8f,4,12.14f},city.solids));
}

TEST_CASE("Blackout Relay connects the authored door, Echo puzzle, reward, and street egress") {
    Fixture fixture(false,true);
    const auto &city=fixture.city;
    const auto find=[&](auto filter)->const Action & {
        const auto action=std::ranges::find_if(city.actions,filter);
        REQUIRE(action!=city.actions.end());
        return *action;
    };
    const auto &dispatch=find([](const Action &a){return a.kind==Use::BlackoutNotice;});
    const auto &power=find([](const Action &a){return a.kind==Use::BlackoutPower;});
    const auto &hatch=find([](const Action &a){return a.discover_site==blackout_site_index;});
    const auto &recorder=find([](const Action &a){return a.kind==Use::Cache && a.token==blackout_recorder;});
    const auto &egress=find([](const Action &a){return a.kind==Use::Checkpoint && a.target==egress_checkpoint_index;});
    Progress progress;
    progress.expedition.tracked=TrackedMission::Blackout;
    auto &state=progress.expedition;
    OperatorState suit;
    REQUIRE(state.apply(power,suit)==Reply::Denied);
    REQUIRE(state.apply(dispatch,suit)==Reply::Granted);
    REQUIRE(state.apply(power,suit)==Reply::Granted);
    CHECK_FALSE(state.allowed(hatch));
    CHECK(state.apply(recorder,suit)==Reply::None);

    CharacterBody raven{{18,-.01f,42}};
    REQUIRE(walk(raven,{18,-4,58},city.solids));
    const auto use=select_action(city.actions,state,{17,-4,57.3f},1.57f,city.solids);
    REQUIRE(use);
    CHECK(&city.actions[*use]==&power);
    REQUIRE(walk(raven,{18,-4,65.1f},city.solids));
    REQUIRE(walk(raven,{43,-4,65.1f},city.solids));
    ScanIndex scan;
    scan.build(city.actions);
    EchoVision pulse;
    REQUIRE(pulse.activate(suit,raven.feet+Vec3{0,.91f,0})==EchoResult::Activated);
    scan.reveal(pulse,city.actions,state,25);
    pulse.step(.81f);
    const auto hit=std::ranges::find_if(pulse.hits(),[&](const ScanHit &entry) {
        return entry.kind==ScanKind::Secret && &city.actions[entry.id]==&hatch && pulse.reached(entry);
    });
    REQUIRE(hit!=pulse.hits().end());
    REQUIRE(discover_echo_site(state,progress.exploration,city.actions[hit->id]));
    CHECK(state.allowed(hatch));

    auto closed=city.solids;
    auto gate=city.doors[hatch.target].motion;
    closed.push_back(gate.collider());
    for (int i=0;i<120;++i) step_character(raven,{}, {.right=1},0,1.f/60,closed);
    CHECK(raven.feet.x<47.9f);
    gate.open=true;
    for (int i=0;i<60;++i) gate.step(1.f/60,raven.feet);
    CHECK(gate.opening==1.f);
    REQUIRE(walk(raven,{53.9f,-4,65.1f},city.solids));
    CHECK(state.apply(recorder,suit)==Reply::Pickup);
    CHECK(state.apply(recorder,suit)==Reply::None);
    REQUIRE(walk(raven,{54,-4,62.75f},city.solids));
    REQUIRE(walk(raven,{54,0,50.4f},city.solids));
    REQUIRE(walk(raven,{54.4f,0,49.55f},city.solids));
    const auto upload=select_action(city.actions,state,raven.feet,0,city.solids);
    REQUIRE(upload);
    CHECK(&city.actions[*upload]==&egress);
    REQUIRE(state.apply(egress,suit)==Reply::Complete);
    CHECK(state.apply(egress,suit)==Reply::Checkpoint);
    CHECK(state.energy_supplies==1);
    CHECK(state.mission==Mission::FindCard);
    CHECK(state.signal==SignalStage::Trace);

    const auto saved=parse_progress(serialize_progress(progress));
    REQUIRE(saved);
    CHECK(saved->expedition.tracked==TrackedMission::Blackout);
    CHECK(saved->expedition.taken(blackout_complete));
    CHECK_FALSE(journal_objective(state.tracked,state,progress.exploration,city.actions).point);
    const auto previous=parse_progress("ECHO_PROGRESS_3 0 0 0 0 0 0 1 0 0 0");
    REQUIRE(previous);
    CHECK(previous->expedition.tracked==TrackedMission::Aster);
    CHECK_FALSE(parse_progress("ECHO_PROGRESS_4 0 0 0 0 0 0 1 0 0 0 9"));
}

TEST_CASE("Above the Silence has a climbable two-way route and a gated transmission") {
    Fixture fixture(false,true);
    const auto &city=fixture.city;
    REQUIRE(city.ladders.size()==1);
    const auto ladder=city.ladders.front();
    constexpr float step=1.f/60;
    constexpr CharacterSettings settings{.gravity=22.f,.jump_speed=7.8f,.step_height=.31f};
    CharacterBody player{ladder.base,{},true};
    Parkour parkour;
    REQUIRE(parkour.start_ladder(ladder,player,false,settings,city.solids));
    for (int i=0;i<150 && parkour.guided();++i) parkour.tick(player,settings,1.f/60,false,city.solids);
    REQUIRE(player.grounded);
    CHECK(player.feet.y==doctest::Approx(ladder.landing.y));
    REQUIRE(parkour.start_ladder(ladder,player,true,settings,city.solids));
    for (int i=0;i<150 && parkour.guided();++i) parkour.tick(player,settings,1.f/60,false,city.solids);
    REQUIRE(player.grounded);
    REQUIRE(parkour.start_ladder(ladder,player,false,settings,city.solids));
    for (int i=0;i<150 && parkour.guided();++i) parkour.tick(player,settings,1.f/60,false,city.solids);
    REQUIRE(walk(player,{12.5f,3.45f,-59.35f},city.solids));
    for (int i=0;i<41;++i)
        step_character(player,settings,{.forward=1.f,.jump=i==0},0,1.f/60,city.solids);
    REQUIRE(player.grounded);
    CHECK(player.feet.y==doctest::Approx(3.55f));
    CHECK(player.feet.z<-62.f);
    REQUIRE(walk(player,{12.65f,3.55f,-63.1f},city.solids));
    REQUIRE(walk(player,{15.95f,3.55f,-64.42f},city.solids));

    Progress progress;
    OperatorState suit;
    const auto find=[&](const auto &pred)->const Action& {
        const auto action=std::ranges::find_if(city.actions,pred);
        REQUIRE(action!=city.actions.end());
        return *action;
    };
    const auto &brief=find([](Action a){return a.kind==Use::RelayBrief;});
    const auto &mast=find([](Action a){return a.kind==Use::RelayMast;});
    const auto &terminal=find([](Action a){return a.kind==Use::Hack && a.target==0;});
    const auto &door=find([](Action a){return a.required_token==above_scan && a.kind==Use::Door;});
    const auto &cache=find([](Action a){return a.token==above_transmission;});
    const auto &lift=find([](Action a){return a.kind==Use::RideLift && a.required_token==above_hack;});
    auto &mission=progress.expedition;
    CHECK_FALSE(mission.allowed(lift));
    CHECK(mission.apply(mast,suit)==Reply::Denied);
    CHECK(mission.apply(brief,suit)==Reply::Granted);
    CHECK(mission.apply(mast,suit)==Reply::Granted);
    CHECK(mission.allowed(terminal));
    const auto selected=select_action(city.actions,mission,player.feet,0,city.solids);
    REQUIRE(selected);
    CHECK(&city.actions[*selected]==&terminal);
    CHECK_FALSE(discover_echo_site(mission,progress.exploration,door));
    CHECK(mission.award(above_hack,2));
    CHECK(mission.allowed(lift));
    CHECK_FALSE(mission.allowed(door));
    CHECK(discover_echo_site(mission,progress.exploration,door));
    CHECK(mission.allowed(door));
    auto gate=city.doors[door.target].motion;
    auto closed=city.solids;
    closed.push_back(gate.collider());
    auto blocked=player;
    REQUIRE(walk(blocked,{16.67f,3.55f,-65.6f},closed));
    for (int i=0;i<40;++i) step_character(blocked,settings,{.right=1},0,step,closed);
    CHECK(blocked.feet.x<17.3f);
    gate.open=true;
    for (int i=0;i<60;++i) gate.step(step,blocked.feet);
    REQUIRE(gate.opening==1.f);
    REQUIRE(walk(player,{16.67f,3.55f,-65.6f},city.solids));
    REQUIRE(walk(player,{19.65f,3.55f,-65.6f},city.solids));
    const auto recovered=select_action(city.actions,mission,player.feet,-1.5707963f,city.solids);
    REQUIRE(recovered);
    CHECK(&city.actions[*recovered]==&cache);
    CHECK(mission.apply(cache,suit)==Reply::Pickup);

    auto car=city.lifts[lift.target].motion;
    CharacterBody rider{{7.95f,ground_level,-64},{},true};
    REQUIRE(car.depart(rider.feet));
    for (int i=0;i<180;++i) car.step(step,rider);
    REQUIRE(car.at(1));
    CHECK(rider.feet.y==doctest::Approx(3.55f));
    auto upper=city.solids;
    upper.push_back(car.deck());
    REQUIRE(walk(rider,{10.5f,3.55f,-64},upper));
    CHECK(mission.apply(Action{Use::Checkpoint,checkpoint,"Checkpoint"},suit)==Reply::Complete);
    CHECK(mission.taken(above_complete));
    CHECK(mission.abilities.credits==7);
    CHECK(mission.apply(Action{Use::Checkpoint,checkpoint,"Checkpoint"},suit)==Reply::Checkpoint);
}

TEST_CASE("The Machine Hunt is traversable from either side and rewards a quiet upload only once") {
    Fixture fixture(false,true);
    const auto &city=fixture.city;
    const auto find=[&](const auto &pred)->const Action& {
        const auto action=std::ranges::find_if(city.actions,pred);
        REQUIRE(action!=city.actions.end());
        return *action;
    };
    const auto &terminal=find([&](Action a){return a.kind==Use::Hack && city.circuits[a.target].machine_network;});
    const auto &hatch=find([](Action a){return a.discover_site==machine_archive_index;});
    const auto &payload=find([](Action a){return a.token==machine_data;});
    const auto &safe=find([](Action a){return a.kind==Use::Checkpoint && a.target==machine_checkpoint_index;});
    CharacterBody west{{22.f,-.01f,-52.f}};
    CharacterBody east{{38.2f,-.01f,-53.f}};
    REQUIRE(walk(west,{25.4f,0,-52.0f},city.solids));
    REQUIRE(walk(east,{30.8f,0,-53.08f},city.solids));
    REQUIRE(walk(east,{27.85f,0,-52.15f},city.solids));
    const auto use=select_action(city.actions,{},west.feet,-1.57f,city.solids);
    REQUIRE(use);
    CHECK(&city.actions[*use]==&terminal);

    Progress progress;
    progress.expedition.tracked=TrackedMission::Machine;
    auto &expedition=progress.expedition;
    OperatorState suit;
    CHECK_FALSE(discover_echo_site(expedition,progress.exploration,hatch));
    CHECK_FALSE(expedition.allowed(hatch));
    CHECK(expedition.award(machine_power,1));
    EchoVision pulse;
    ScanIndex index;
    index.build(city.actions);
    REQUIRE(pulse.activate(suit,{31.f,.91f,-51.5f})==EchoResult::Activated);
    index.reveal(pulse,city.actions,expedition,25);
    CHECK(std::ranges::any_of(pulse.hits(),[](const ScanHit &hit){return hit.label=="Concealed machine archive";}));
    REQUIRE(discover_echo_site(expedition,progress.exploration,hatch));
    CHECK(expedition.allowed(hatch));

    REQUIRE(walk(east,{32.8f,0,-52.9f},city.solids));
    auto closed=city.solids;
    closed.push_back(city.doors[hatch.target].motion.collider());
    auto stopped=east;
    for (int i=0;i<70;++i) step_character(stopped,{}, {.forward=1.f},0,1.f/60,closed);
    CHECK(stopped.feet.z>-53.9f);
    REQUIRE(walk(east,{32.8f,0,-55.95f},city.solids));
    const auto loot=select_action(city.actions,expedition,east.feet,-1.05f,city.solids);
    REQUIRE(loot);
    CHECK(&city.actions[*loot]==&payload);
    CHECK(expedition.apply(payload,suit)==Reply::Pickup);
    CHECK(expedition.apply(safe,suit,false)==Reply::Denied);
    CHECK(expedition.apply(safe,suit,true)==Reply::Complete);
    CHECK(expedition.apply(safe,suit,true)==Reply::Checkpoint);
    CHECK(expedition.health_supplies==1);
    CHECK(expedition.energy_supplies==1);
    CHECK(expedition.abilities.credits==3);
    const auto saved=parse_progress(serialize_progress(progress));
    REQUIRE(saved);
    CHECK(saved->expedition.tracked==TrackedMission::Machine);
    CHECK(saved->expedition.taken(machine_complete));
    CHECK(saved->expedition.mission==Mission::FindCard);
}

TEST_CASE("Watchline annex has two entrances, supported guards and a physically gated power vault") {
    Fixture fixture(false,true);
    const auto &city=fixture.city;
    auto west=CharacterBody{{-18.4f,0,-54.9f}};
    auto east=CharacterBody{{-6.4f,0,-54.0f}};
    REQUIRE(walk(west,{-16.9f,0,-54.9f},city.solids));
    REQUIRE(walk(east,{-8.5f,0,-54.0f},city.solids));
    REQUIRE(walk(east,{-10.10f,0,-54.1f},city.solids));
    REQUIRE(walk(east,{-10.10f,0,-57.27f},city.solids));
    REQUIRE(walk(east,{-13.f,0,-57.27f},city.solids));

    const auto hatch=std::ranges::find(city.actions,combat_archive_index,&Action::discover_site);
    REQUIRE(hatch!=city.actions.end());
    REQUIRE(walk(east,{-15.1f,0,-57.4f},city.solids));
    auto shut=city.solids;
    auto portal=city.doors[hatch->target].motion;
    shut.push_back(portal.collider());
    auto stopped=east;
    for (int i=0;i<90;++i) step_character(stopped,{}, {.forward=1.f},0,1.f/60,shut);
    CHECK(stopped.feet.z>-58.25f);
    portal.open=true;
    for (int i=0;i<90;++i) portal.step(1.f/60,east.feet);
    REQUIRE(portal.opening==1.f);
    REQUIRE(walk(east,{-15.1f,0,-59.9f},city.solids));

    SecurityCrew guards;
    guards.create(fixture.app.main_world(),city,make_art(fixture.renderer,false),false);
    std::array<Target,SecurityCrew::population> bodies;
    CHECK(guards.targets(bodies)==SecurityCrew::population);
    guards.restore_annex(1);
    CHECK(guards.targets(bodies)==SecurityCrew::population-1);
    CHECK(guards.roster()[SecurityCrew::annex_first].health==0);
    CHECK(guards.roster()[SecurityCrew::annex_first+1].health>0);
    const auto exit=std::ranges::find_if(city.actions,[](const Action &a){return a.label=="NEXUS maintenance exit";});
    REQUIRE(exit!=city.actions.end());
    Expedition expedition;
    CHECK_FALSE(expedition.allowed(*exit));
    expedition.operation.stage=BlackoutStage::Return;
    CHECK(expedition.allowed(*exit));
    CharacterBody escape{{-9.7f,0,-59.7f}};
    REQUIRE(walk(escape,{-6.7f,0,-59.7f},city.solids));
}
