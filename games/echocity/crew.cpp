#include "crew.h"

#include <algorithm>
#include <cmath>

namespace echo {
using namespace lam::three;
namespace {

struct Post {
    RobotKind kind;
    Bounds area;
    float level;
    std::array<Vec3,4> patrol;
};

constexpr std::array posts{
    Post{RobotKind::Sentinel,{{-18,0,-79},{17,2,-53}},-.01f,
         {{{-7,0,-59},{-7,0,-68},{0,0,-71},{8,0,-60}}}},
    Post{RobotKind::Watcher,{{-19,3,-80},{19,5,-52}},3.85f,
         {{{-10,0,-64},{0,0,-59},{9,0,-69},{-7,0,-73}}}},
    Post{RobotKind::Sentinel,{{40,0,-63},{78,2,-19}},-.01f,
         {{{62.4f,0,-54},{64,0,-40},{61,0,-31},{54,0,-33}}}},
    Post{RobotKind::Sentinel,{{38,0,-61},{66,2,-25}},-.01f,
         {{{39,0,-53},{39,0,-39},{48,0,-32},{52,0,-35}}}},
    Post{RobotKind::Watcher,{{57,2,-63},{77,5,-19}},3.45f,
         {{{62.5f,0,-58},{64.8f,0,-47},{64,0,-32},{60.8f,0,-24}}}},
    Post{RobotKind::Hunter,{{42.7f,.07f,-55.7f},{59.2f,2.8f,-38.3f}},ground_level,
         {{{51,0,-53.9f},{51.2f,0,-49},{51,0,-43},{51.7f,0,-40.1f}}}},
    Post{RobotKind::Sentinel,{{40.9f,-4,69.8f},{48.85f,-1,79.5f}},-4.f,
         {{{46.8f,0,77.7f},{44,0,77.4f},{44,0,71.2f},{46.5f,0,71.8f}}}},
    Post{RobotKind::Sentinel,{{48.4f,-4,61.76f},{59.6f,-1.5f,68.1f}},-4.f,
         {{{58.1f,0,63.15f},{51.85f,0,63.2f},{51.1f,0,65.55f},{58,0,64.6f}}}},
    Post{RobotKind::Sentinel,{{25.2f,.07f,32.3f},{42.7f,2.8f,49.7f}},ground_level,
         {{{34,0,34.7f},{34.5f,0,39.9f},{34,0,46.8f},{33.4f,0,42.8f}}}},
};

constexpr Rgb ink{37,43,53}, gunmetal{76,84,96}, red{255,75,86}, steel{107,112,123};
constexpr float active_radius=29.f, idle_radius=42.f;

float region_distance(Bounds b,Vec3 p) {
    const float x=std::max({b.min.x-p.x,p.x-b.max.x,0.f});
    const float z=std::max({b.min.z-p.z,p.z-b.max.z,0.f});
    return x*x+z*z;
}

} // namespace

void SecurityCrew::create(lam::World &world,const City &city,const Art &art,bool models) {
    have_models_=models;
    first_post_=city.practice ? population-1:0;
    moving_solids_.reserve(120);
    for (std::size_t i=first_post_;i<population;++i) {
        const auto &post=posts[i];
        travel_queries_[i].nearby.reserve(32);
        sensor_queries_[i].nearby.reserve(120);
        for (std::size_t j=0;j<city.doors.size();++j)
            if (region_distance(post.area,city.doors[j].motion.closed.min)<25.f*25.f) regional_doors_[i].push_back(j);
        nav_[i].bake(post.area,post.level,profile(post.kind),city.solids,post.kind==RobotKind::Watcher);
        auto &robot=robots_[i];
        robot.kind=post.kind;
        for (std::size_t w=0;w<post.patrol.size();++w)
            robot.patrol[w]=nav_[i].snap(post.patrol[w]).value_or(Vec3{post.patrol[w].x,post.level,post.patrol[w].z});
        robot.position=robot.home=robot.patrol[0];
        robot.goal=robot.last_known=robot.position;
        robot.timer=.35f+static_cast<float>(i)*.13f;
        robot.patrol_index=1;
        const auto heading=robot.patrol[1]-robot.home;
        robot.yaw=std::atan2(-heading.x,-heading.z);
        if (!models) continue;

        auto &model=models_[i];
        const auto part=[&](MeshId mesh,Rgb tint,float emission=0) {
            const auto entity=world.create();
            world.add<Transform3D>(entity);
            world.add<MeshInstance>(entity,MeshInstance{mesh,{tint,{},emission}}).visible=false;
            model.parts[model.count++]=entity;
        };
        if (robot.kind==RobotKind::Watcher) {
            part(art.slope,gunmetal); part(art.armor,ink); part(art.armor,red,.98f);
            for (int s=0;s<2;++s) {
                part(art.slope,steel); part(art.armor,ink); part(art.armor,red,.90f);
            }
            part(art.slope,red,.80f);
            for (int side=0;side<2;++side) part(art.armor,steel,.25f);
        } else {
            part(art.slope,gunmetal); part(art.armor,ink); part(art.armor,steel);
            part(art.slope,ink); part(art.armor,red,1.f); part(art.slope,gunmetal);
            for (int side=0;side<2;++side) { part(art.armor,steel); part(art.armor,red,.90f); }
            for (int s=0;s<2;++s) {
                part(art.slope,gunmetal); part(art.armor,ink); part(art.slope,steel); part(art.armor,ink);
                part(art.armor,gunmetal); part(art.armor,ink); part(art.slope,gunmetal); part(art.armor,steel);
            }
        }
    }
}

std::size_t SecurityCrew::nearby(Vec3 p,float radius,std::span<std::size_t> ids) const {
    std::size_t count=0;
    for (std::size_t i=first_post_;i<population && count<ids.size();++i) {
        if (region_distance(posts[i].area,p)>radius*radius) continue;
        const auto offset=robots_[i].position-p;
        if (dot(offset,offset)<=radius*radius) ids[count++]=i;
    }
    return count;
}

void SecurityCrew::highlight(std::size_t id,float duration) {
    if (id<population) highlight_robot(robots_[id],duration);
}

void SecurityCrew::clear_highlights() {
    for (auto &robot:robots_) robot.outlined=0;
}

void SecurityCrew::reset() {
    threat_=Detection::Hidden;
    noises_=NoiseField{};
    active_=0;
    contact_=false;
    for (auto &r:robots_) {
        const auto home=r.home;
        const auto patrol=r.patrol;
        const auto kind=r.kind;
        r=Robot{};
        r.kind=kind;
        r.position=r.home=r.goal=r.last_known=home;
        r.patrol=patrol;
        r.patrol_index=1;
        r.yaw=std::atan2(home.x-patrol[1].x,home.z-patrol[1].z);
    }
}

float SecurityCrew::step(const City &city,PlayerContact player,float dt,Soundscape &audio,bool relay_jammed) {
    noises_.step(dt);
    constexpr float size=12;
    const std::array cell{static_cast<int>(std::floor(player.feet.x/size)),
                          static_cast<int>(std::floor(player.feet.z/size))};
    if (cell!=player_cell_) {
        const Vec3 center{(static_cast<float>(cell[0])+.5f)*size,0,(static_cast<float>(cell[1])+.5f)*size};
        std::uint32_t mask=0;
        for (std::size_t i=first_post_;i<population;++i) {
            if (region_distance(posts[i].area,center)<(idle_radius+9.f)*(idle_radius+9.f)) mask|=1u<<i;
            else if ((active_regions_&(1u<<i))!=0) {
                auto &robot=robots_[i];
                robot.was_near=false;
                robot.sensed=false;
                robot.awareness=0;
                if (robot.behavior!=Behavior::Patrol && robot.behavior!=Behavior::Idle) {
                    robot.behavior=Behavior::Return;
                    robot.path_index=robot.path_size=0;
                    robot.route_time=0;
                }
            }
        }
        active_regions_=mask;
        player_cell_=cell;
    }
    threat_=Detection::Hidden;
    active_=0;
    float damage=0;
    for (std::size_t i=first_post_;i<population;++i) {
        if ((active_regions_&(1u<<i))==0) continue;
        auto &robot=robots_[i];
        if (relay_jammed && i==1) {
            robot.sensed=false;
            robot.awareness=0;
            robot.behavior=Behavior::Return;
            robot.outlined=std::max(0.f,robot.outlined-dt);
            continue;
        }
        const Vec3 offset=player.feet-robot.position;
        const float squared=dot(offset,offset);
        robot.was_near=squared<idle_radius*idle_radius;
        if (!robot.was_near) {
            // Forget stale alerts while this patrol is dormant, without teleporting the unit.
            if (robot.behavior!=Behavior::Patrol && robot.behavior!=Behavior::Idle) {
                robot.behavior=Behavior::Return;
                robot.path_index=robot.path_size=0;
                robot.route_time=0;
            }
            robot.awareness=std::max(0.f,robot.awareness-dt*.3f);
            robot.sensed=false;
            robot.outlined=std::max(0.f,robot.outlined-dt);
            continue;
        }
        const bool close=squared<active_radius*active_radius;
        if (close) ++active_;
        robot.sense_clock+=dt;
        const float interval=close ? .115f:.26f;
        const bool sense=robot.sense_clock>=interval;
        if (!close && !sense) {
            threat_=std::max(threat_,detection(robot));
            continue;
        }
        const float sensor_dt=sense ? robot.sense_clock:0.f;
        if (sense) robot.sense_clock=0;
        const float sensor_radius=sense && noises_.echo_recent() ? 24.f:14.f;
        const auto stable=city.collision.query(robot.position,sense ? sensor_radius:2.1f,
                                               sense ? sensor_queries_[i]:travel_queries_[i]);
        auto blockers=stable;
        bool copied=false;
        for (const auto index:regional_doors_[i]) {
            const auto &door=city.doors[index].motion;
            const auto near=door.closed.min-robot.position;
            if (door.opening>=1.f || dot(near,near)> (sense ? sensor_radius*sensor_radius:12.f)) continue;
            if (!copied) { moving_solids_.assign(stable.begin(),stable.end()); copied=true; }
            moving_solids_.push_back(door.collider());
        }
        if (copied) blockers=moving_solids_;
        const auto state=robot.behavior;
        const auto event=update_robot(robot,nav_[i],player,noises_,blockers,close ? dt:sensor_dt,sensor_dt);
        if (event.raised_alarm) {
            std::array<std::size_t,population> ids;
            const auto count=nearby(robot.position,16.f,ids);
            for (std::size_t n=0;n<count;++n)
                if (ids[n]!=i) receive_alert(robots_[ids[n]],robot.last_known);
            audio.emit({SoundCue::Detection,robot.position,.89f});
            if (robot.kind==RobotKind::Watcher) audio.emit({SoundCue::Alert,robot.position,.74f});
        }
        if (event.warned) audio.emit({SoundCue::EnemyWarn,robot.position,.88f});
        if (event.damage>0) {
            damage=std::max(damage,event.damage);
            audio.emit({SoundCue::EnemyStrike,robot.position,.9f});
        }
        if (event.footstep) audio.emit({robot.kind==RobotKind::Watcher ?
            (static_cast<unsigned>(robot.phase)%7u<2u ? SoundCue::Scan:SoundCue::Drone) :
            robot.kind==RobotKind::Hunter ? SoundCue::HeavyStep:SoundCue::RobotStep,robot.position,.50f});
        if (state!=robot.behavior && robot.behavior==Behavior::Suspicious)
            audio.emit({SoundCue::Suspicion,robot.position,.74f});
        if (state!=robot.behavior && robot.behavior==Behavior::Chase)
            audio.emit({SoundCue::Pursuit,robot.position,.68f});
        if (state!=robot.behavior && robot.kind==RobotKind::Watcher && robot.behavior==Behavior::Investigate)
            audio.emit({SoundCue::Scan,robot.position,.52f});
        threat_=std::max(threat_,detection(robot));
    }
    if (threat_>=Detection::Detected) contact_=true;
    if (threat_==Detection::Hidden && contact_) {
        audio.emit({SoundCue::Escape,{},.62f,false});
        contact_=false;
    }
    return damage;
}

void SecurityCrew::pose(lam::World &world,Vec3 player,double time) {
    if (!have_models_) return;
    const auto clock=static_cast<float>(time);
    const auto distant_pose=static_cast<int>(time*8.0);
    for (std::size_t i=first_post_;i<population;++i) {
        const Robot &r=robots_[i];
        auto &model=models_[i];
        const Vec3 delta=player-r.position;
        const float distance=dot(delta,delta);
        if (distance>=82.f*82.f) {
            if (model.visible) {
                for (std::size_t j=0;j<model.count;++j) world.get<MeshInstance>(model.parts[j]).visible=false;
                model.visible=false;
            }
            continue;
        }
        if (distance>42.f*42.f && model.visible && model.last_distant_pose==distant_pose) continue;
        model.visible=true;
        model.last_distant_pose=distant_pose;
        std::size_t cursor=0;
        const bool alerted=r.behavior==Behavior::Alert || r.behavior==Behavior::Attack || r.behavior==Behavior::Chase;
        const float flash=alerted ? .60f+.39f*std::abs(std::sin(clock*14.f)):.76f;
        const float scale=r.kind==RobotKind::Hunter ? 1.18f:1.f;
        const float scan=alerted ? 0.f:.29f*std::sin(clock*(r.kind==RobotKind::Watcher ? 2.7f:1.8f)+static_cast<float>(i));
        const Rgb optic=alerted ? red:r.outlined>0 ? Rgb{105,216,251}:Rgb{243,183,94};
        const float bob=r.kind==RobotKind::Watcher ? .18f*std::sin(clock*3.2f+static_cast<float>(i)):
                        .014f*std::sin(clock*3.4f+static_cast<float>(i));
        const float cy=std::cos(r.yaw), sy=std::sin(r.yaw);
        const auto part=[&](Vec3 offset,Vec3 size,float tilt=0,float glow=-1.f,float twist=0.f,bool shown=true) {
            const auto id=model.parts[cursor++];
            const Vec3 turned{offset.x*cy+offset.z*sy,offset.y,-offset.x*sy+offset.z*cy};
            const Vec3 world_pos=r.position+Vec3{0,bob,0}+turned*scale;
            world.get<Transform3D>(id)={world_pos,{tilt,r.yaw+twist,0},size*scale};
            auto &mesh=world.get<MeshInstance>(id);
            mesh.visible=shown;
            mesh.echo_enemy=std::min(1.f,r.outlined*2.8f);
            if (glow>=0) { mesh.material.emission=glow; mesh.material.tint=optic; }
            else if (cursor==1u) mesh.material.emission=r.outlined>0 ? .85f:0.f;
        };
        if (r.kind==RobotKind::Watcher) {
            part({0,0,0},{.92f,.29f,.83f});
            part({0,-.17f,-.09f},{.57f,.23f,.44f});
            part({0,-.10f,-.44f},{.39f,.18f,.19f},0,flash,scan);
            for (float s:{-1.f,1.f}) {
                part({s*.49f,-.01f,.13f},{.62f,.11f,.28f},0,-1,s*.42f);
                part({s*.73f,.01f,.09f},{.46f,.19f,.41f},0,-1,clock*9.f*s);
                part({s*.74f,-.12f,.10f},{.34f,.065f,.34f},0,flash);
            }
            part({0,-.40f,-.17f},{.10f,.40f,.10f},.22f,flash,0,
                 alerted || std::sin(clock*4.f+static_cast<float>(i))>.15f);
            for (float s : {-1.f,1.f})
                part({s*.31f,.21f,.24f},{.13f,.38f,.22f},-.48f,-1,s*.33f);
            continue;
        }
        const float gait=std::sin(r.phase*6.f)*(r.behavior==Behavior::Idle ? .04f:.42f);
        const float strike=r.behavior==Behavior::Attack ?
            std::clamp(r.timer/profile(r.kind).windup,0.f,1.f):0.f;
        part({0,1.23f,.03f},{.65f,.58f,.40f},-.06f-strike*.12f);
        part({0,.92f,.03f},{.40f,.23f,.33f});
        part({0,1.34f,.25f},{.40f,.39f,.19f});
        part({0,1.63f,-.04f},{.37f,.33f,.38f},-.10f,-1,scan);
        part({0,1.66f,-.24f},{.31f,.071f,.048f},-.10f,flash,scan);
        part({0,1.36f,-.195f},{.48f,.18f,.09f},-.16f);
        for (float s : {-1.f,1.f}) {
            const bool hunter=r.kind==RobotKind::Hunter;
            part({s*(hunter ? .28f:.17f),hunter ? 1.54f:1.39f,.28f},
                 {hunter ? .23f:.12f,hunter ? .45f:.31f,.19f},-.24f);
            part({s*(hunter ? .29f:.185f),hunter ? 1.49f:1.44f,.39f},
                 {.08f,.025f,.035f},0,flash);
        }
        for (const float s:{-1.f,1.f}) {
            const float arm=r.behavior==Behavior::Attack ? -.66f-(1.f-strike)*.86f:s*gait*.70f;
            const float leg=-s*gait;
            const Vec3 shoulder{s*(r.kind==RobotKind::Hunter ? .417f:.355f),1.36f,.01f};
            const Vec3 elbow=shoulder+rotate({0,-.25f,0},{arm,0,0});
            const Vec3 hip{s*.166f,.89f,0};
            const Vec3 knee=hip+rotate({0,-.41f,0},{leg,0,0});
            part(shoulder,{.28f,.27f,.29f},arm);
            part(shoulder+rotate({0,-.13f,0},{arm,0,0}),{.18f,.25f,.17f},arm);
            part(elbow+rotate({0,-.13f,0},{arm-.13f,0,0}),{.22f,.30f,.20f},arm-.13f);
            part(elbow+rotate({0,-.28f,0},{arm-.13f,0,0}),{.17f,.15f,.19f},arm);
            part(hip+rotate({0,-.18f,0},{leg,0,0}),{.22f,.43f,.22f},leg);
            part(knee,{.23f,.18f,.21f},leg*.25f);
            part(knee+Vec3{0,-.19f,.02f},{.21f,.40f,.23f},leg*.25f);
            part(knee+Vec3{0,-.38f,-.068f},{.24f,.175f,.35f});
        }
    }
}

} // namespace echo
