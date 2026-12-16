#include "crew.h"
#include "showcase_assets.h"

#include <numbers>

#include <algorithm>
#include <cassert>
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
    Post{RobotKind::Stalker,{{24.1f,0,-58.1f},{37.9f,2.7f,-48.5f}},-.01f,
         {{{27.3f,0,-56.8f},{25.6f,0,-54.1f},{31.4f,0,-51.4f},{35.5f,0,-52.8f}}}},
    Post{RobotKind::Sentinel,{{-17.5f,0,-58.1f},{-8.f,2,-49.f}},-.01f,
         {{{-13.3f,0,-55.7f},{-14.4f,0,-54.6f},{-12.4f,0,-52.6f},{-10.1f,0,-53.9f}}}},
    Post{RobotKind::Watcher,{{-17.f,2,-59.1f},{-8.f,5,-49.f}},2.85f,
         {{{-9.65f,0,-54.3f},{-11.2f,0,-56.9f},{-14.6f,0,-53.9f},{-13.6f,0,-51.1f}}}},
};

constexpr Rgb ink{35,43,55}, gunmetal{77,96,111}, red{255,75,86}, steel{127,150,160};
constexpr std::size_t relay_watcher=1, yard_stalker=9, range_guard=8;
static_assert(posts.size()==SecurityCrew::population);
constexpr float active_radius=29.f, idle_radius=42.f;

float region_distance(Bounds b,Vec3 p) {
    const float x=std::max({b.min.x-p.x,p.x-b.max.x,0.f});
    const float z=std::max({b.min.z-p.z,p.z-b.max.z,0.f});
    return x*x+z*z;
}

} // namespace

void SecurityCrew::load_models(Renderer &renderer) {
    constexpr std::array names{"sentinel.glb","watcher.glb","hunter.glb","stalker.glb"};
    constexpr std::array clips{"Idle","Walk","Attack","Death"};
    constexpr std::array heights{1.78f,.67f,2.13f,1.69f};
    for (std::size_t i=0;i<names.size();++i) {
        const auto asset=load_skinned_glb(visual_blob(names[i]));
        if (!asset || asset->surfaces.size()>models_[0].parts.size()) continue;
        const auto textures=cache_images(renderer,names[i],asset->images);
        auto &kit=visual_kits_[i];
        std::array<Matrix,max_character_joints> matrices;
        skin_character(*asset,asset->bind_pose,matrices);
        float min_y=1e6f,max_y=-1e6f,min_x=1e6f,max_x=-1e6f;
        for (const auto &part:asset->surfaces) {
            std::vector<Vertex> unique(part.vertices.size()),triangles(part.indices.size());
            deform_surface(part,matrices,unique,triangles);
            for (const auto &vertex:triangles) {
                min_y=std::min(min_y,vertex.position.y);
                max_y=std::max(max_y,vertex.position.y);
                min_x=std::min(min_x,vertex.position.x);
                max_x=std::max(max_x,vertex.position.x);
            }
        }
        if (max_y-min_y<.02f || max_x-min_x<.02f) continue;
        const float height=heights[i]/(max_y-min_y);
        const float width=std::min(height,(i==1 ? 1.85f:i==2 ? 1.57f:1.19f)/(max_x-min_x));
        kit.scale={width,height,std::min(height,width*1.24f)};
        kit.base=-min_y*height-(i==1 ? heights[i]*.53f:0.f);
        for (std::size_t motion=0;motion<clips.size();++motion) {
            const auto clip=std::ranges::find_if(asset->clips,[&](const AnimationClip &c) {
                return c.name==clips[motion] || (motion==3 && c.name=="Dead");
            });
            const int frames=motion==3 ? 2:motion==0 ? 3:motion==1 ? 5:4;
            for (int index=0;index<frames;++index) {
                SkeletonPose pose=asset->bind_pose;
                if (clip!=asset->clips.end())
                    sample_clip(*asset,static_cast<std::size_t>(clip-asset->clips.begin()),
                                clip->length*static_cast<float>(index)/static_cast<float>(frames),pose);
                skin_character(*asset,pose,matrices);
                auto &frame=kit.motion[motion].emplace_back();
                for (const auto &part:asset->surfaces) {
                    std::vector<Vertex> unique(part.vertices.size()),triangles(part.indices.size());
                    deform_surface(part,matrices,unique,triangles);
                    frame.push_back({renderer.add_mesh(triangles),bind_images(part.material,part.maps,textures)});
                }
            }
        }
    }
}

void SecurityCrew::create(lam::World &world,const City &city,const Art &art,bool models,Renderer *renderer) {
    if (models && renderer) load_models(*renderer);
    have_models_=models;
    first_post_=city.training ? annex_first:city.practice ? range_guard:0;
    last_post_=city.training || city.expanded ? population:yard_stalker;
    moving_solids_.reserve(120);
    for (std::size_t i=first_post_;i<last_post_;++i) {
        auto post=posts[i];
        if (city.training) {
            const float y=i==annex_first ? -.01f:2.70f;
            const float x=i==annex_first ? 26.4f:43.3f;
            post.area={{x-2.3f,y,55.1f},{x+2.4f,y+2.4f,66.4f}};
            post.level=y;
            post.patrol={{{x,y,61.5f},{x,y,64.4f},{x+1.2f,y,63.3f},{x,y,58.8f}}};
        }
        areas_[i]=post.area;
        travel_queries_[i].nearby.reserve(32);
        sensor_queries_[i].nearby.reserve(120);
        for (std::size_t j=0;j<city.doors.size();++j)
            if (region_distance(post.area,city.doors[j].motion.closed.min)<25.f*25.f) regional_doors_[i].push_back(j);
        for (std::size_t j=0;j<city.lifts.size();++j)
            if (region_distance(post.area,city.lifts[j].motion.shaft.min)<25.f*25.f) regional_lifts_[i].push_back(j);
        nav_[i].bake(post.area,post.level,profile(post.kind),city.solids,post.kind==RobotKind::Watcher);
        auto &robot=robots_[i];
        robot.kind=post.kind;
        robot.health=robot_health(post.kind);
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
        const auto &kit=visual_kits_[static_cast<std::size_t>(robot.kind)];
        if (!kit.motion[0].empty()) {
            for (const auto &surface:kit.motion[0][0]) part(surface.mesh,surface.material.tint);
            continue;
        }
        if (robot.kind==RobotKind::Watcher) {
            part(art.slope,gunmetal); part(art.armor,ink); part(art.actuator,red,.98f);
            for (int s=0;s<2;++s) {
                part(art.slope,steel); part(art.duct,ink); part(art.armor,red,.90f);
            }
            part(art.slope,red,.80f);
            for (int side=0;side<2;++side) {
                part(art.armor,steel,.25f); part(art.actuator,steel); part(art.armor,gunmetal);
                part(art.slope,ink); part(art.armor,red,.80f);
            }
        } else if (robot.kind==RobotKind::Stalker) {
            part(art.slope,ink); part(art.armor,gunmetal); part(art.slope,steel); part(art.armor,red,.96f);
            part(art.armor,ink); part(art.armor,red,.80f);
            for (int side=0;side<2;++side) {
                part(art.armor,gunmetal); part(art.actuator,steel); part(art.slope,ink);
                part(art.actuator,steel); part(art.armor,gunmetal); part(art.slope,steel);
                part(art.armor,red,.75f); part(art.slope,ink);
            }
        } else {
            part(art.slope,gunmetal); part(art.armor,ink); part(art.armor,steel);
            part(art.slope,ink); part(art.armor,red,1.f); part(art.slope,gunmetal);
            for (int side=0;side<2;++side) { part(art.armor,steel); part(art.armor,red,.90f); }
            for (int s=0;s<2;++s) {
                part(art.slope,gunmetal); part(art.armor,ink); part(art.slope,steel); part(art.armor,ink);
                part(art.armor,gunmetal); part(art.actuator,ink); part(art.slope,gunmetal); part(art.armor,steel);
            }
            for (int side=0;side<2;++side) {
                part(art.actuator,steel); part(art.armor,ink); part(art.slope,gunmetal); part(art.armor,red,.85f);
            }
            part(art.actuator,steel);
            part(art.armor,red,.82f);
        }
    }
}

std::size_t SecurityCrew::nearby(Vec3 p,float radius,std::span<std::size_t> ids) const {
    std::size_t count=0;
    for (std::size_t i=first_post_;i<last_post_ && count<ids.size();++i) {
        if (robots_[i].health<=0 || region_distance(areas_[i],p)>radius*radius) continue;
        const auto offset=robots_[i].position-p;
        if (dot(offset,offset)<=radius*radius) ids[count++]=i;
    }
    return count;
}

void SecurityCrew::highlight(std::size_t id,float duration) {
    if (id>=first_post_ && id<last_post_) highlight_robot(robots_[id],duration);
}

void SecurityCrew::clear_highlights() {
    for (auto &robot:robots_) robot.outlined=0;
}

std::size_t SecurityCrew::targets(std::span<Target> result) const {
    std::size_t count=0;
    for (std::size_t i=first_post_;i<last_post_ && count<result.size();++i) {
        const auto &robot=robots_[i];
        if (robot.health<=0) continue;
        const auto specs=profile(robot.kind);
        auto p=robot.position;
        const bool drone=robot.kind==RobotKind::Watcher;
        const float radius=drone ? .76f:specs.radius;
        Bounds body{p-Vec3{radius,drone ? .41f:0.f,radius},
                    p+Vec3{radius,drone ? .43f:specs.height,radius}};
        std::optional<Bounds> core;
        if (robot.outlined>0 && hunter_core_exposure(robot)>.5f) {
            const auto center=p+rotate({0,1.55f,.44f},{0,robot.yaw,0});
            const Vec3 size{.23f,.22f,.23f};
            core=Bounds{center-size,center+size};
        }
        result[count++]={i,body,core};
    }
    return count;
}

RobotHit SecurityCrew::strike(const Hit &hit,Vec3 attacker) {
    if (hit.id<first_post_ || hit.id>=last_post_) return RobotHit::Ignored;
    return hit_robot(robots_[hit.id],hit,attacker);
}

void SecurityCrew::restore_annex(unsigned defeated) {
    for (unsigned i=0;i<2;++i)
        if (defeated & (1u<<i)) robots_[annex_first+i].health=0;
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
        r.health=robot_health(kind);
        r.position=r.home=r.goal=r.last_known=home;
        r.patrol=patrol;
        r.patrol_index=1;
        r.yaw=std::atan2(home.x-patrol[1].x,home.z-patrol[1].z);
    }
}

float SecurityCrew::step(const City &city,PlayerContact player,float dt,Soundscape &audio,float relay_jam,float machine_jam) {
    noises_.step(dt);
    constexpr float size=12;
    const std::array cell{static_cast<int>(std::floor(player.feet.x/size)),
                          static_cast<int>(std::floor(player.feet.z/size))};
    if (cell!=player_cell_) {
        const Vec3 center{(static_cast<float>(cell[0])+.5f)*size,0,(static_cast<float>(cell[1])+.5f)*size};
        std::uint32_t mask=0;
        for (std::size_t i=first_post_;i<last_post_;++i) {
            if (region_distance(areas_[i],center)<(idle_radius+9.f)*(idle_radius+9.f)) mask|=1u<<i;
            else if ((active_regions_&(1u<<i))!=0) {
                auto &robot=robots_[i];
                robot.was_near=false;
                robot.sensed=false;
                robot.awareness=0;
                if (robot.behavior!=Behavior::Patrol && robot.behavior!=Behavior::Idle &&
                    robot.behavior!=Behavior::Shutdown && robot.behavior!=Behavior::Recover) {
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
    std::array<std::size_t,population> radio;
    std::size_t radio_count=0;
    for (std::size_t i=first_post_;i<last_post_;++i) {
        if ((active_regions_&(1u<<i))==0) continue;
        auto &robot=robots_[i];
        if (robot.health<=0) continue;
        const float jam=i==relay_watcher ? relay_jam:i==yard_stalker ? machine_jam:0.f;
        if (jam_robot(robot,jam)) audio.emit({SoundCue::RobotShutdown,robot.position,.75f});
        const Vec3 offset=player.feet-robot.position;
        const float squared=dot(offset,offset);
        robot.was_near=squared<idle_radius*idle_radius;
        if (!robot.was_near) {
            if (robot.behavior==Behavior::Shutdown && jam<=0) {
                robot.behavior=Behavior::Return;
                robot.timer=0;
            }
            // Forget stale alerts while this patrol is dormant, without teleporting the unit.
            if (robot.behavior!=Behavior::Patrol && robot.behavior!=Behavior::Idle &&
                    robot.behavior!=Behavior::Shutdown && robot.behavior!=Behavior::Recover) {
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
        const float interval=close ? (robot.behavior==Behavior::Chase || robot.behavior==Behavior::Attack ? .095f:.13f):
                             .30f;
        const bool sense=robot.sense_clock>=interval;
        if (!close && !sense) {
            threat_=std::max(threat_,detection(robot));
            continue;
        }
        const float sensor_dt=sense ? robot.sense_clock:0.f;
        if (sense) robot.sense_clock=0;
        const float sensor_radius=noises_.echo_recent() ? 24.f:robot.kind==RobotKind::Stalker ? 18.f:16.f;
        const auto stable=city.collision.query(robot.position,sense ? sensor_radius:2.1f,
                                               sense ? sensor_queries_[i]:travel_queries_[i]);
        auto blockers=stable;
        bool copied=false;
        const auto append=[&](Bounds bounds) {
            if (!copied) { moving_solids_.assign(stable.begin(),stable.end()); copied=true; }
            moving_solids_.push_back(bounds);
        };
        for (const auto index:regional_doors_[i]) {
            const auto &door=city.doors[index].motion;
            const auto near=door.closed.min-robot.position;
            if (door.opening>=1.f || dot(near,near)> (sense ? sensor_radius*sensor_radius:12.f)) continue;
            append(door.collider());
        }
        for (const auto index:regional_lifts_[i]) {
            const auto &lift=city.lifts[index].motion;
            const float radius=sense ? sensor_radius:4.f;
            if (region_distance(lift.shaft,robot.position)>radius*radius) continue;
            append(lift.deck());
            for (unsigned floor=0;floor<2;++floor)
                if (!lift.at(floor)) append(lift.landing_gate(floor));
            if (lift.moving()) append(lift.car_gate());
        }
        if (copied) blockers=moving_solids_;
        const auto state=robot.behavior;
        const auto event=update_robot(robot,nav_[i],player,noises_,blockers,close ? dt:sensor_dt,sensor_dt);
        if (event.raised_alarm) {
            radio[radio_count++]=i;
            audio.emit({SoundCue::Detection,robot.position,.89f});
            if (robot.kind==RobotKind::Watcher) audio.emit({SoundCue::Alert,robot.position,.74f});
        }
        if (event.warned) audio.emit({robot.kind==RobotKind::Hunter ? SoundCue::HunterCharge:SoundCue::EnemyWarn,robot.position,.88f});
        if (event.struck && robot.kind==RobotKind::Hunter) audio.emit({SoundCue::HunterPulse,robot.attack_target,.87f});
        if (state==Behavior::Shutdown && robot.behavior==Behavior::Recover)
            audio.emit({SoundCue::RobotRecover,robot.position,.67f});
        if (event.damage>0) {
            damage=std::max(damage,event.damage);
            audio.emit({SoundCue::EnemyStrike,robot.position,.9f});
        }
        if (event.footstep) audio.emit({robot.kind==RobotKind::Watcher ?
            (static_cast<unsigned>(robot.phase)%7u<2u ? SoundCue::Scan:SoundCue::Drone) :
            robot.kind==RobotKind::Hunter ? SoundCue::HeavyStep:robot.kind==RobotKind::Stalker ? SoundCue::StalkerStep:SoundCue::RobotStep,robot.position,.50f});
        if (state!=robot.behavior && robot.behavior==Behavior::Suspicious)
            audio.emit({SoundCue::Suspicion,robot.position,.74f});
        if (state!=robot.behavior && robot.behavior==Behavior::Chase)
            audio.emit({SoundCue::Pursuit,robot.position,.68f});
        if (state!=robot.behavior && robot.kind==RobotKind::Watcher && robot.behavior==Behavior::Investigate)
            audio.emit({SoundCue::Scan,robot.position,.52f});
        threat_=std::max(threat_,detection(robot));
    }
    // Dispatch after updating every unit. Receivers take separate search lanes and do not retransmit.
    for (const auto source:std::span(radio).first(radio_count)) {
        std::array<std::size_t,population> ids;
        const auto &sender=robots_[source];
        const auto count=nearby(sender.position,sender.kind==RobotKind::Watcher ? 23.f:17.f,ids);
        for (std::size_t n=0;n<count;++n) {
            const auto id=ids[n];
            if (id==source || std::abs(robots_[id].position.y-sender.position.y)>5.f) continue;
            const float side=(id%2u ? -1.f:1.f)*(2.3f+.7f*static_cast<float>(id%3u));
            receive_alert(robots_[id],sender.last_known,{side,0,2.f});
        }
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

    for (std::size_t i=first_post_;i<last_post_;++i) {
        const Robot &r=robots_[i];
        auto &model=models_[i];
        const Vec3 delta=player-r.position;
        const float distance=dot(delta,delta);
        if (distance>=82.f*82.f || r.health<=0) {
            if (model.visible) {
                for (std::size_t j=0;j<model.count;++j) world.get<MeshInstance>(model.parts[j]).visible=false;
                model.visible=false;
            }
            continue;
        }
        const bool urgent=r.behavior==Behavior::Attack || r.impact>0;
        const int pose_tick=static_cast<int>(time*(distance>41.f*41.f ? 8.0:urgent ? 60.0:distance>21.f*21.f ? 16.0:28.0));
        if (model.visible && model.last_distant_pose==pose_tick) continue;
        model.visible=true;
        model.last_distant_pose=pose_tick;
        std::size_t cursor=0;
        const bool alerted=r.behavior==Behavior::Alert || r.behavior==Behavior::Attack || r.behavior==Behavior::Chase;
        const float flash=alerted ? .60f+.39f*std::abs(std::sin(clock*14.f)):.76f;
        const bool offline=r.behavior==Behavior::Shutdown, waking=r.behavior==Behavior::Recover;
        const bool detail=distance<33.f*33.f;
        const float scale=r.kind==RobotKind::Hunter ? 1.21f:1.f;
        const float scan=alerted ? 0.f:.29f*std::sin(clock*(r.kind==RobotKind::Watcher ? 2.7f:1.8f)+static_cast<float>(i));
        const Rgb optic=r.hit_flash>0 ? Rgb{255,220,159}:alerted ? red:r.outlined>0 ? Rgb{105,216,251}:Rgb{243,183,94};
        const auto &kit=visual_kits_[static_cast<std::size_t>(r.kind)];
        if (!kit.motion[0].empty()) {
            const bool stepping=r.behavior==Behavior::Patrol || r.behavior==Behavior::Return ||
                                r.behavior==Behavior::Chase || r.behavior==Behavior::Investigate ||
                                r.behavior==Behavior::Retreat || r.behavior==Behavior::Search;
            const std::size_t mode=offline ? 3:r.behavior==Behavior::Attack ? 2:stepping ? 1:0;
            const auto &sequence=kit.motion[mode];
            const float rate=mode==2 ? 12.f:mode==1 ? (alerted ? 15.f:9.f):4.f;
            const auto frame=offline ? sequence.size()-1:(static_cast<std::size_t>(clock*rate)+i)%sequence.size();
            const float hover=r.kind==RobotKind::Watcher ? .095f*std::sin(clock*3.f+static_cast<float>(i)):0.f;
            for (std::size_t j=0;j<model.count;++j) {
                const auto entity=model.parts[j];
                auto &mesh=world.get<MeshInstance>(entity);
                mesh.mesh=sequence[frame][j].mesh;
                mesh.material=sequence[frame][j].material;
                mesh.visible=true;
                mesh.echo_enemy=std::min(1.f,r.outlined*2.8f);
                if (mesh.material.emission>.22f) {
                    mesh.material.tint=optic;
                    mesh.material.emission=offline ? .06f:flash;
                }
                world.get<Transform3D>(entity)={r.position+Vec3{0,kit.base+hover,0},
                    {r.hit_flash*.20f,r.yaw+std::numbers::pi_v<float>,0},kit.scale};
            }
            continue;
        }
        const float bob=offline ? -.22f+.36f*r.disrupted:r.kind==RobotKind::Watcher ? .12f*std::sin(clock*3.2f+static_cast<float>(i)):
                        .014f*std::sin(clock*3.4f+static_cast<float>(i));
        const float cy=std::cos(r.yaw), sy=std::sin(r.yaw);
        const auto part=[&](Vec3 offset,Vec3 size,float tilt=0,float glow=-1.f,float twist=0.f,bool shown=true) {
            const auto id=model.parts[cursor++];
            const Vec3 turned{offset.x*cy+offset.z*sy,offset.y,-offset.x*sy+offset.z*cy};
            const Vec3 world_pos=r.position+Vec3{0,bob,0}+turned*scale;
            world.get<Transform3D>(id)={world_pos,{tilt+(offline ? .27f:waking ? .16f*r.timer:r.hit_flash*.47f),r.yaw+twist,0},size*scale};
            auto &mesh=world.get<MeshInstance>(id);
            mesh.visible=shown;
            mesh.echo_enemy=std::min(1.f,r.outlined*2.8f);
            if (glow>=0) { mesh.material.emission=offline ? .025f:glow; mesh.material.tint=optic; }
            else if (cursor==1u) mesh.material.emission=r.outlined>0 ? .85f:0.f;
        };
        if (r.kind==RobotKind::Watcher) {
            part({0,0,0},{.92f,.29f,.83f});
            part({0,-.17f,-.09f},{.57f,.23f,.44f});
            part({0,-.10f,-.44f},{.25f,.14f,.24f},1.57f,flash,scan);
            for (float s:{-1.f,1.f}) {
                part({s*.49f,-.01f,.13f},{.62f,.11f,.28f},0,-1,s*.42f);
                part({s*.76f,.06f,.09f},{.62f,.15f,.61f},0,-1,s*.3f);
                part({s*.74f,-.12f,.10f},{.34f,.065f,.34f},0,flash);
            }
            part({0,-.40f,-.17f},{.10f,.40f,.10f},.22f,flash,0,
                 alerted || std::sin(clock*4.f+static_cast<float>(i))>.15f);
            for (float s : {-1.f,1.f}) {
                part({s*.31f,.21f,.24f},{.13f,.38f,.22f},-.48f,-1,s*.33f);
                part({s*.76f,.07f,.09f},{.16f,.115f,.16f},0,-1,clock*6.f*s,detail);
                part({s*.76f,.082f,.09f},{.41f,.027f,.078f},0,-1,offline ? s:clock*17.f*s,detail);
                part({s*.41f,-.104f,-.26f},{.22f,.20f,.37f},-.28f,-1,s*.38f);
                part({s*.54f,-.17f,-.33f},{.104f,.061f,.12f},0,flash,0,detail);
            }
            assert(cursor==model.count);
            continue;
        }
        const float gait=offline ? 0.f:std::sin(r.phase*6.f)*(r.behavior==Behavior::Idle ? .04f:.42f);
        if (r.kind==RobotKind::Stalker) {
            const float pitch=r.behavior==Behavior::Attack ? -.30f:0.f;
            part({0,.88f,.09f},{.42f,.37f,.92f},pitch);
            part({0,1.04f,.08f},{.51f,.18f,.68f},pitch);
            part({0,.94f,-.37f},{.40f,.24f,.34f},pitch);
            part({0,.96f,-.55f},{.25f,.075f,.08f},pitch,flash,scan);
            part({0,.70f,.48f},{.25f,.21f,.31f});
            part({0,.73f,.65f},{.14f,.065f,.035f},0,flash);
            for (const float side:{-1.f,1.f}) {
                for (const float fore:{-1.f,1.f}) {
                    const float step=gait*side*fore;
                    part({side*.27f,.74f,fore*.27f},{.36f,.14f,.24f},step);
                    part({side*.42f,.57f,fore*.36f},{.20f,.17f,.20f},1.57f);
                    part({side*.50f,.39f,fore*.36f+step*.20f},{.15f,.45f,.16f},fore*.46f+step);
                }
                part({side*.47f,.18f,-.49f+side*gait*.26f},{.19f,.13f,.30f},0,flash,0,detail);
                part({side*.44f,.17f,.48f-side*gait*.24f},{.21f,.15f,.29f},0);
            }
            assert(cursor==model.count);
            continue;
        }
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
        const bool hunter=r.kind==RobotKind::Hunter;
        for (const float s:{-1.f,1.f}) {
            part({s*.26f,1.16f,.08f},{.20f,.15f,.19f},1.57f, -1,0,detail);
            part({s*(hunter ? .48f:.34f),1.44f,-.08f},{.26f,.20f,.33f},-.23f);
            part({s*(hunter ? .52f:.40f),1.53f,.08f},{hunter ? .43f:.25f,.22f,.53f},-.37f);
            part({s*(hunter ? .52f:.40f),1.53f,-.20f},{.17f,.07f,.045f},-.24f,flash,0,detail);
        }
        const float exposed=hunter_core_exposure(r);
        part({0,1.28f,.32f},{hunter ? .36f:.18f,.10f,.35f},1.57f);
        part({0,1.28f,.39f},{hunter ? .18f:.09f,.10f,.088f},0,
             hunter && r.outlined>0 ? exposed:flash*.55f,0,hunter || detail);
        assert(cursor==model.count);
    }
}

} // namespace echo
