#include "security.h"

#include <algorithm>
#include <cmath>
#include <numbers>

namespace echo {
using lam::three::dot;
using lam::three::normalized;

namespace {
constexpr float tau=2.f*std::numbers::pi_v<float>;
constexpr float cell_size=.90f;
constexpr std::array dx{1,-1,0,0}, dz{0,0,1,-1};
float flat_squared(Vec3 p) { return p.x*p.x+p.z*p.z; }
float flat_length(Vec3 p) { return std::sqrt(flat_squared(p)); }

bool intersects(Vec3 a,Vec3 b,Bounds bounds) {
    const Vec3 v=b-a;
    const std::array origin{a.x,a.y,a.z}, direction{v.x,v.y,v.z};
    const std::array low{bounds.min.x,bounds.min.y,bounds.min.z},high{bounds.max.x,bounds.max.y,bounds.max.z};
    float low_t=.001f,high_t=.999f;
    for (std::size_t axis=0;axis<3;++axis) {
        if (std::abs(direction[axis])<.00001f) {
            if (origin[axis]<low[axis] || origin[axis]>high[axis]) return false;
            continue;
        }
        const float l=(low[axis]-origin[axis])/direction[axis],h=(high[axis]-origin[axis])/direction[axis];
        low_t=std::max(low_t,std::min(l,h));
        high_t=std::min(high_t,std::max(l,h));
        if (low_t>high_t) return false;
    }
    return true;
}

void enter(Robot &r,Behavior behavior,float seconds=0) {
    if (r.behavior==behavior) return;
    r.behavior=behavior;
    r.timer=seconds;
    r.route_time=0;
    r.path_size=r.path_index=0;
    if (behavior==Behavior::Attack) r.strike_applied=false;
}

Vec3 eyesight(const Robot &r) { return r.position+Vec3{0,profile(r.kind).eye,0}; }
Vec3 target_eye(PlayerContact p) { return p.feet+Vec3{0,p.crouched ? .72f:1.25f,0}; }

bool in_attack_range(const Robot &r,PlayerContact p,std::span<const Bounds> blockers) {
    const auto params=profile(r.kind);
    return params.reach>0 && std::abs(r.position.y-p.feet.y)<.65f &&
           flat_squared(p.feet-r.position)<params.reach*params.reach && ray_clear(eyesight(r),target_eye(p),blockers);
}
} // namespace

RobotProfile profile(RobotKind kind) {
    switch(kind) {
        case RobotKind::Sentinel: return {13,.63f,1.56f,.35f,1.80f,1.6f,3.0f,1.27f,.69f,1.65f,16,1.0f,1.45f,1.f};
        case RobotKind::Watcher: return {15.f,.49f,-.11f,.47f,.54f,2.05f,3.15f,0,0,0,0,1.18f,2.15f,.48f};
        case RobotKind::Hunter: return {12,.64f,1.73f,.52f,2.05f,1.12f,2.38f,4.1f,.99f,2.15f,30,.86f,2.7f,1.16f};
        case RobotKind::Stalker: return {10,.54f,.96f,.29f,1.25f,2.1f,4.45f,1.10f,.54f,1.4f,12,1.28f,1.2f,1.45f};
    }
    return {};
}

void NoiseField::emit(Vec3 position,NoiseKind kind,float custom_radius) {
    constexpr std::array radii{7.f,14.f,2.15f,8.7f,10.5f,0.f,12.f,7.4f,6.1f,10.2f,19.f};
    const float radius=kind==NoiseKind::Echo ? custom_radius:radii[static_cast<unsigned>(kind)];
    if (radius<=0) return;
    events_[next_++%events_.size()]={position,radius,.55f,kind};
    active_time_=.55f;
    if (kind==NoiseKind::Echo) echo_time_=.55f;
}

void NoiseField::step(float dt) {
    if (active_time_<=0) return;
    active_time_-=dt;
    echo_time_-=dt;
    for (auto &event:events_) event.remaining-=dt;
}

bool NoiseField::recent() const { return active_time_>0; }

std::optional<Vec3> NoiseField::hear(Vec3 listener,std::span<const Bounds> blockers,RobotKind kind) const {
    if (!recent() || (kind==RobotKind::Watcher && !echo_recent())) return {};
    float best=0;
    std::optional<Vec3> heard;
    for (const auto &event:events_) {
        if (event.remaining<=0 || std::abs(event.position.y-listener.y)>3.9f) continue;
        if (kind==RobotKind::Watcher && event.kind!=NoiseKind::Echo && event.kind!=NoiseKind::Weapon) continue;
        const float sensitivity=profile(kind).hearing;
        const float range=event.radius*sensitivity;
        const float squared=dot(event.position-listener,event.position-listener);
        if (squared>=range*range) continue;
        const float radius=ray_clear(listener,event.position+Vec3{0,.38f,0},blockers) ? range:range*.36f;
        const float signal=(radius-std::sqrt(squared))*event.remaining;
        if (signal>best) { best=signal; heard=event.position; }
    }
    return heard;
}

bool ray_clear(Vec3 from,Vec3 to,std::span<const Bounds> blockers) {
    return std::ranges::none_of(blockers,[&](Bounds b){return intersects(from,to,b);});
}

bool travel_clear(Vec3 from,Vec3 to,const RobotProfile &r,std::span<const Bounds> blockers) {
    // Ground robots ignore the supporting floor but react to low crates and narrow door jambs.
    for (const auto &b:blockers) {
        if (b.max.y<=from.y+.10f || b.min.y>=from.y+r.height-.05f) continue;
        const Bounds grown{{b.min.x-r.radius,from.y-.25f,b.min.z-r.radius},
                           {b.max.x+r.radius,from.y+.25f,b.max.z+r.radius}};
        if (intersects(from,to,grown)) return false;
    }
    return true;
}

bool sees(const Robot &r,PlayerContact p,std::span<const Bounds> blockers) {
    const auto params=profile(r.kind);
    const Vec3 target=target_eye(p);
    const Vec3 offset=target-eyesight(r);
    const float range=params.vision*(p.crouched ? .72f:p.climbing ? 1.05f:1.f);
    if (dot(offset,offset)>range*range) return false;
    if (r.kind!=RobotKind::Watcher && std::abs(r.position.y-p.feet.y)>1.45f) return false;
    const Vec3 ahead=lam::three::rotate({0,0,-1},{0,r.yaw,0});
    const float distance=flat_length(offset);
    const float facing=distance>.001f ? dot(ahead,{offset.x,0,offset.z})/distance:1.f;
    return (distance<1.5f || facing>=params.cone) && ray_clear(eyesight(r),target,blockers);
}

void receive_alert(Robot &r,Vec3 point,Vec3 sweep_offset) {
    if (r.radio_lock>0 || r.behavior==Behavior::Shutdown || r.behavior==Behavior::Recover) return;
    if (r.behavior==Behavior::Chase || r.behavior==Behavior::Attack || r.behavior==Behavior::Alert) return;
    r.last_known=point;
    r.search_offset=sweep_offset;
    r.has_search_offset=flat_squared(sweep_offset)>.1f;
    r.radio_lock=3.f;
    r.awareness=std::max(r.awareness,.79f);
    enter(r,Behavior::Investigate,3.2f);
}

bool jam_robot(Robot &r,float duration) {
    if (duration<=0 || r.behavior==Behavior::Shutdown) return false;
    enter(r,Behavior::Shutdown,duration);
    r.awareness=0;
    r.sensed=false;
    r.has_search_offset=false;
    r.disrupted=.32f;
    return true;
}

float hunter_core_exposure(const Robot &r) {
    if (r.kind!=RobotKind::Hunter) return 0;
    return r.behavior==Behavior::Attack || r.impact>0 || r.behavior==Behavior::Retreat ? 1.f:.35f;
}

float robot_health(RobotKind kind) {
    constexpr std::array health{78.f,56.f,142.f,66.f};
    return health[static_cast<unsigned>(kind)];
}

RobotHit hit_robot(Robot &robot,const Hit &hit,Vec3 attacker) {
    if (robot.health<=0 || hit.damage<=0 || !std::isfinite(hit.damage)) return RobotHit::Ignored;
    const float armor=robot.kind==RobotKind::Hunter && !hit.core && hit.weapon!=Weapon::Emp ? .63f:1.f;
    const float weak=hit.core ? 1.65f:1.f;
    robot.health=std::max(0.f,robot.health-hit.damage*armor*weak);
    robot.hit_flash=.24f;
    if (robot.health==0) {
        robot.awareness=0;
        robot.sensed=false;
        robot.outlined=0;
        robot.was_near=false;
        return RobotHit::Defeated;
    }
    if (hit.shutdown>0 && jam_robot(robot,hit.shutdown)) return RobotHit::Jammed;
    if (robot.behavior!=Behavior::Shutdown && robot.behavior!=Behavior::Recover) {
        if (robot.behavior!=Behavior::Attack && robot.behavior!=Behavior::Chase)
            enter(robot,Behavior::Alert,.28f);
        robot.last_known=attacker;
        robot.awareness=1.f;
        robot.hidden_time=0.f;
    }
    return RobotHit::Damage;
}

void highlight_robot(Robot &r,float duration) { r.outlined=std::max(r.outlined,duration); }

Detection detection(const Robot &r) {
    if (!r.was_near || r.health<=0) return Detection::Hidden;
    if (r.behavior==Behavior::Attack || r.behavior==Behavior::Chase || r.behavior==Behavior::Retreat) return Detection::Pursued;
    if (r.behavior==Behavior::Alert) return Detection::Detected;
    return r.awareness>.13f || r.behavior==Behavior::Search ? Detection::Suspicious:Detection::Hidden;
}

std::string_view behavior_name(Behavior b) {
    constexpr std::array<std::string_view,12> names{"Idle","Patrol","Suspicious","Investigate","Alert","Chase","Attack","Search","Return","Retreat","Shutdown","Recover"};
    return names[static_cast<unsigned>(b)];
}

Vec3 Navigation::center(int i) const {
    return {area_.min.x+(static_cast<float>(i%columns_)+.5f)*cell_size,y_,
            area_.min.z+(static_cast<float>(i/columns_)+.5f)*cell_size};
}

void Navigation::bake(Bounds area,float y,RobotProfile kind,std::span<const Bounds> blockers,bool airborne) {
    area_=area;
    y_=y;
    columns_=std::clamp(static_cast<int>((area.max.x-area.min.x)/cell_size),1,64);
    rows_=std::clamp(static_cast<int>((area.max.z-area.min.z)/cell_size),1,64);
    const auto size=static_cast<std::size_t>(columns_*rows_);
    links_.assign(size,0);
    frontier_.reserve(size*4);
    costs_.resize(size);
    cached_first_=cached_last_=cached_avoid_=-1;
    reverse_.reserve(size);
    parents_.resize(size);
    const auto stays_on_floor=[&](Vec3 p) {
        return airborne || std::ranges::any_of(blockers,[&](Bounds b) {
            return b.max.y>=y_-.14f && b.max.y<=y_+.105f && p.x>=b.min.x && p.x<=b.max.x &&
                   p.z>=b.min.z && p.z<=b.max.z;
        });
    };
    constexpr unsigned char walkable=16;
    for (int i=0;i<columns_*rows_;++i) {
        const Vec3 p=center(i);
        if (stays_on_floor(p) && travel_clear(p,p,kind,blockers))
            links_[static_cast<std::size_t>(i)]=walkable;
    }
    for (int z=0;z<rows_;++z) for (int x=0;x<columns_;++x) {
        const int from=z*columns_+x;
        if (!links_[static_cast<std::size_t>(from)]) continue;
        for (unsigned direction=0;direction<dx.size();++direction) {
            const int tx=x+dx[direction],tz=z+dz[direction];
            if (tx<0 || tx>=columns_ || tz<0 || tz>=rows_) continue;
            const int to=tz*columns_+tx;
            if (links_[static_cast<std::size_t>(to)] && stays_on_floor((center(from)+center(to))*.5f) &&
                travel_clear(center(from),center(to),kind,blockers))
                links_[static_cast<std::size_t>(from)]|=static_cast<unsigned char>(1u<<direction);
        }
    }
}

bool Navigation::contains(Vec3 p) const {
    return columns_>0 && p.x>=area_.min.x && p.x<=area_.max.x && p.z>=area_.min.z && p.z<=area_.max.z;
}

bool Navigation::supported(Vec3 p) const {
    if (!contains(p)) return false;
    const int x=static_cast<int>((p.x-area_.min.x)/cell_size);
    const int z=static_cast<int>((p.z-area_.min.z)/cell_size);
    return x<columns_ && z<rows_ && links_[static_cast<std::size_t>(z*columns_+x)]!=0;
}

int Navigation::closest(Vec3 p) const {
    if (columns_==0) return -1;
    int best=-1;
    float distance=25.f;
    const int xc=std::clamp(static_cast<int>((p.x-area_.min.x)/cell_size),0,columns_-1);
    const int zc=std::clamp(static_cast<int>((p.z-area_.min.z)/cell_size),0,rows_-1);
    const int exact=zc*columns_+xc;
    if (links_[static_cast<std::size_t>(exact)] && flat_squared(center(exact)-p)<.45f*.45f) return exact;
    for (int z=std::max(0,zc-5);z<std::min(rows_,zc+6);++z) {
        for (int x=std::max(0,xc-5);x<std::min(columns_,xc+6);++x) {
            const int i=z*columns_+x;
            if (!links_[static_cast<std::size_t>(i)]) continue;
            auto d=center(i)-p;
            d.y=0;
            const float squared=dot(d,d);
            if (squared<distance) { distance=squared; best=i; }
        }
    }
    return best;
}

std::optional<Vec3> Navigation::snap(Vec3 p) const {
    const int i=closest(p);
    return i<0 ? std::optional<Vec3>{}:center(i);
}

std::size_t Navigation::route(Vec3 from,Vec3 to,std::span<Vec3> output,std::optional<Vec3> avoid) {
    const int first=closest(from),last=closest(to);
    if (first<0 || last<0 || output.empty()) return 0;
    const int blocked=avoid ? closest(*avoid):-1;
    if (first!=cached_first_ || last!=cached_last_ || blocked!=cached_avoid_) {
        cached_first_=first;
        cached_last_=last;
        cached_avoid_=blocked;
        reverse_.clear();
        frontier_.clear();
        std::fill(costs_.begin(),costs_.end(),columns_*rows_);
        const auto heuristic=[&](int cell) {
            return std::abs(cell%columns_-last%columns_)+std::abs(cell/columns_-last/columns_);
        };
        const auto farther=[](Frontier a,Frontier b) {
            return a.estimate==b.estimate ? a.cost<b.cost:a.estimate>b.estimate;
        };
        const auto push=[&](int cell,int cost) {
            frontier_.push_back({cell,cost,cost+heuristic(cell)});
            std::push_heap(frontier_.begin(),frontier_.end(),farther);
        };
        costs_[static_cast<std::size_t>(first)]=0;
        parents_[static_cast<std::size_t>(first)]=first;
        push(first,0);
        while (!frontier_.empty()) {
            std::pop_heap(frontier_.begin(),frontier_.end(),farther);
            const auto node=frontier_.back();
            const int current=node.cell,cost=node.cost;
            frontier_.pop_back();
            if (cost!=costs_[static_cast<std::size_t>(current)]) continue;
            if (current==last) {
                for (int i=last;;i=parents_[static_cast<std::size_t>(i)]) {
                    reverse_.push_back(i);
                    if (i==first) break;
                }
                break;
            }
            for (unsigned direction=0;direction<dx.size();++direction) {
                if ((links_[static_cast<std::size_t>(current)]&(1u<<direction))==0) continue;
                const int adjacent=current+dx[direction]+dz[direction]*columns_;
                if (adjacent==blocked && adjacent!=last) continue;
                auto &best=costs_[static_cast<std::size_t>(adjacent)];
                if (cost+1>=best) continue;
                best=cost+1;
                parents_[static_cast<std::size_t>(adjacent)]=current;
                push(adjacent,best);
            }
        }
    }
    const auto count=std::min(output.size(),reverse_.size());
    for (std::size_t i=0;i<count;++i) output[i]=center(reverse_[reverse_.size()-1-i]);
    return count;
}

RobotEvent update_robot(Robot &r,Navigation &nav,PlayerContact p,const NoiseField &sound,
                        std::span<const Bounds> blockers,float dt,float sensor_dt) {
    RobotEvent events;
    if (r.health<=0) return events;
    r.hit_flash=std::max(0.f,r.hit_flash-dt);
    const auto config=profile(r.kind);
    r.was_near=true;
    r.timer-=dt;
    r.cooldown=std::max(0.f,r.cooldown-dt);
    r.ping=std::max(0.f,r.ping-dt);
    r.outlined=std::max(0.f,r.outlined-dt);
    r.radio_lock=std::max(0.f,r.radio_lock-dt);
    r.impact=std::max(0.f,r.impact-dt);
    r.disrupted=std::max(0.f,r.disrupted-dt);
    r.detour=std::max(0.f,r.detour-dt);
    if (r.behavior==Behavior::Shutdown || r.behavior==Behavior::Recover) {
        if (r.timer<=0) {
            if (r.behavior==Behavior::Shutdown) enter(r,Behavior::Recover,.85f);
            else enter(r,Behavior::Return);
        }
        return events;
    }
    const bool flying=r.kind==RobotKind::Watcher;
    if (sensor_dt>0) {
        r.sensed=sees(r,p,blockers);
        if (r.sensed) {
            r.last_known=p.feet;
            r.has_search_offset=false;
            r.hidden_time=0;
            const float dist=flat_length(p.feet-r.position);
            const float proximity=std::clamp(1.22f-.32f*dist/config.vision,.86f,1.15f);
            const float speed=config.acquisition*proximity*(p.crouched ? .55f:p.sprinting || p.evasive ? 1.75f:1.15f);
            r.awareness=std::min(1.f,r.awareness+sensor_dt*speed);
            if (r.awareness>=1.f && (r.behavior!=Behavior::Alert && r.behavior!=Behavior::Chase && r.behavior!=Behavior::Attack)) {
                enter(r,Behavior::Alert,.42f);
                events.raised_alarm=true;
            } else if (r.awareness>.18f && (r.behavior==Behavior::Idle || r.behavior==Behavior::Patrol || r.behavior==Behavior::Return)) {
                enter(r,Behavior::Suspicious,.55f);
            }
        } else {
            r.hidden_time+=sensor_dt;
            const auto heard=sound.hear(eyesight(r),blockers,r.kind);
            if (heard && (r.behavior==Behavior::Idle || r.behavior==Behavior::Patrol ||
                          r.behavior==Behavior::Return || r.behavior==Behavior::Suspicious || r.behavior==Behavior::Investigate)) {
                r.last_known=*heard;
                r.awareness=std::max(r.awareness,.40f);
                if (r.behavior!=Behavior::Investigate) enter(r,Behavior::Suspicious,.39f);
            } else r.awareness=std::max(0.f,r.awareness-sensor_dt*.22f);
        }
    }

    Vec3 target=r.position;
    float speed=0;
    const float to_memory=flat_squared(r.last_known-r.position);
    switch(r.behavior) {
        case Behavior::Shutdown: case Behavior::Recover:
            break;
        case Behavior::Retreat:
            target=r.position+normalized(Vec3{r.position.x-r.attack_target.x,0,r.position.z-r.attack_target.z})*2.f;
            speed=config.patrol_speed;
            if (r.timer<=0) enter(r,r.hidden_time>config.persistence ? Behavior::Search:Behavior::Chase,3.6f);
            break;
        case Behavior::Idle:
            if (r.kind==RobotKind::Watcher) r.yaw=std::remainder(r.yaw+dt*.64f,tau);
            if (r.timer<=0) enter(r,Behavior::Patrol);
            break;
        case Behavior::Patrol:
            target=r.patrol[r.patrol_index];
            if (flat_squared(target-r.position)<.65f*.65f) {
                r.patrol_index=(r.patrol_index+1u)%static_cast<unsigned>(r.patrol.size());
                enter(r,Behavior::Idle,.44f);
            } else speed=config.patrol_speed;
            break;
        case Behavior::Suspicious:
            target=r.last_known;
            if (r.timer<=0) enter(r,Behavior::Investigate,5.f);
            break;
        case Behavior::Investigate:
            target=r.last_known;
            speed=config.patrol_speed*1.2f;
            if (r.timer<=0 || (to_memory<.75f*.75f && !r.sensed)) enter(r,Behavior::Search,2.7f);
            break;
        case Behavior::Alert:
            target=r.last_known;
            if (r.timer<=0) enter(r,Behavior::Chase);
            break;
        case Behavior::Chase:
            target=r.last_known;
            speed=config.chase_speed;
            if (r.hidden_time>config.persistence) enter(r,Behavior::Search,3.6f);
            else if (r.cooldown<=0 && r.sensed && in_attack_range(r,p,blockers)) {
                r.attack_target=p.feet;
                enter(r,Behavior::Attack,config.windup);
                events.warned=true;
                speed=0;
            }
            break;
        case Behavior::Attack:
            target=r.attack_target;
            if (r.timer<=0 && !r.strike_applied) {
                r.strike_applied=true;
                r.cooldown=config.cooldown;
                events.struck=true;
                r.impact=.28f;
                const bool hunter=r.kind==RobotKind::Hunter;
                const float footprint=hunter ? .92f:1.2f;
                if (flat_squared(p.feet-r.attack_target)<=footprint*footprint && in_attack_range(r,p,blockers))
                    events.damage=config.damage;
                if (r.hidden_time>config.persistence) enter(r,Behavior::Search,3.f);
                else if (hunter) enter(r,Behavior::Retreat,.48f);
                else enter(r,Behavior::Chase);
            }
            break;
        case Behavior::Search:
            target=r.last_known+(r.has_search_offset ? r.search_offset:Vec3{});
            if (r.timer>1.1f && flat_squared(target-r.position)>.9f*.9f) speed=config.patrol_speed;
            else { target=r.position; r.yaw=std::remainder(r.yaw+dt*1.8f,tau); }
            if (r.timer<=0 && !r.sensed) enter(r,Behavior::Return);
            break;
        case Behavior::Return:
            target=r.home;
            speed=config.patrol_speed;
            if (flat_squared(target-r.position)<.72f*.72f) {
                r.awareness=0;
                enter(r,Behavior::Patrol);
            }
            break;
    }

    r.route_time-=dt;
    const bool changing=flat_squared(target-r.goal)>1.45f*1.45f;
    const bool within=nav.contains(target);
    const bool exhausted=r.path_index>=r.path_size;
    const bool needs_route=r.route_time<=0 && (changing || exhausted);
    if (speed>0 && (needs_route || (changing && r.route_time<.16f))) {
        r.goal=target;
        r.route_time=.48f;
        r.path_index=0;
        const Vec3 direct{target.x,r.position.y,target.z};
        const auto between=(r.position+direct)*.5f;
        const bool support=flying || (nav.supported(direct) && nav.supported(between));
        if (within && support && flat_squared(target-r.position)<4.f &&
            travel_clear(r.position,direct,config,blockers)) {
            r.path[0]=direct;
            r.path_size=1;
        } else r.path_size=nav.route(r.position,target,r.path,
            r.detour>0 ? std::optional{r.blocked_target}:std::nullopt);
    }
    if (speed>0 && r.path_index<r.path_size) {
        Vec3 point=r.path[r.path_index];
        point.y=r.position.y;
        if (flat_squared(point-r.position)<.11f*.11f) {
            ++r.path_index;
            if (r.path_index<r.path_size) {
                point=r.path[r.path_index];
                point.y=r.position.y;
            }
        }
        const Vec3 delta=point-r.position;
        const float dist=flat_length(delta);
        if (dist>.015f && r.path_index<r.path_size) {
            const Vec3 next=r.position+delta*(std::min(dist,speed*dt)/dist);
            if (nav.contains(next) && (flying || nav.supported(next)) &&
                travel_clear(r.position,next,config,blockers)) {
                r.position=next;
                target=point;
                r.phase+=std::min(dist,speed*dt);
                if (r.ping<=0) {
                    events.footstep=true;
                    r.ping=flying ? 1.7f:speed>2.3f ? .32f:.49f;
                }
            } else {
                r.path_index=r.path_size;
                r.blocked_target=point;
                r.detour=1.15f;
                r.route_time=.28f;
            }
        }
    }
    if (flying) {
        const bool scanning=r.behavior==Behavior::Investigate || r.behavior==Behavior::Search ||
                            r.behavior==Behavior::Chase || r.behavior==Behavior::Alert;
        const float level=scanning ? std::clamp(r.last_known.y+2.85f,r.home.y-.48f,r.home.y+3.6f):r.home.y;
        const float movement=std::clamp(level-r.position.y,-dt*1.25f,dt*1.6f);
        if (std::abs(movement)>.001f)
            r.position=r.position+lam::three::sweep_character_box(r.position,config.radius,config.height,{0,movement,0},blockers);
    }
    const Vec3 facing=target-r.position;
    if (flat_squared(facing)>.13f*.13f) {
        const float desired=std::atan2(-facing.x,-facing.z);
        r.yaw=std::remainder(r.yaw+std::clamp(std::remainder(desired-r.yaw,tau),-dt*5.2f,dt*5.2f),tau);
    }
    return events;
}

} // namespace echo
