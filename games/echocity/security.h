#pragma once

#include "combat.h"
#include "exploration.h"
#include <optional>

namespace echo {
enum class RobotKind { Sentinel, Watcher, Hunter, Stalker };
enum class Behavior { Idle, Patrol, Suspicious, Investigate, Alert, Chase, Attack, Search, Return, Retreat, Shutdown, Recover };
enum class Detection { Hidden, Suspicious, Detected, Pursued };
enum class NoiseKind { Walk, Sprint, Crouch, Jump, Land, Echo, Slide, Dodge, Climb, Circuit, Weapon };

struct NoisePulse {
    Vec3 position;
    float radius;
    float remaining;
    NoiseKind kind;
};

class NoiseField {
public:
    void emit(Vec3 position, NoiseKind kind,float custom_radius=0);
    void step(float dt);
    bool recent() const;
    bool echo_recent() const { return echo_time_>0; }
    std::optional<Vec3> hear(Vec3 listener,std::span<const Bounds> blockers,RobotKind kind=RobotKind::Sentinel) const;
private:
    std::array<NoisePulse,12> events_{};
    unsigned next_=0;
    float active_time_=0,echo_time_=0;
};

struct RobotProfile {
    float vision,cone,eye,radius,height,patrol_speed,chase_speed,reach,windup,cooldown,damage;
    float acquisition=1.f, persistence=1.35f, hearing=1.f;
};
RobotProfile profile(RobotKind kind);

struct Robot {
    RobotKind kind=RobotKind::Sentinel;
    Behavior behavior=Behavior::Idle;
    Vec3 position,home,last_known,goal,attack_target,search_offset;
    float yaw=0,awareness=0,timer=.55f,cooldown=0,hidden_time=0;
    float route_time=0,phase=0,ping=0,outlined=0,sense_clock=0;
    float radio_lock=0, impact=0, disrupted=0, detour=0;
    Vec3 blocked_target;
    float health=80.f, hit_flash=0;
    bool sensed=false,was_near=false,has_search_offset=false;
    bool strike_applied=false;
    unsigned patrol_index=0;
    std::array<Vec3,4> patrol{};
    std::array<Vec3,96> path{};
    std::size_t path_index=0,path_size=0;
};

struct PlayerContact {
    Vec3 feet;
    bool crouched=false;
    bool sprinting=false;
    bool evasive=false, climbing=false;
};
struct RobotEvent {
    bool warned=false,raised_alarm=false,footstep=false,struck=false;
    float damage=0;
};

bool ray_clear(Vec3 from,Vec3 to,std::span<const Bounds> blockers);
bool travel_clear(Vec3 from,Vec3 to,const RobotProfile &r,std::span<const Bounds> blockers);
bool sees(const Robot &robot,PlayerContact player,std::span<const Bounds> blockers);
void receive_alert(Robot &listener,Vec3 point,Vec3 sweep_offset={});
bool jam_robot(Robot &robot,float duration);
float hunter_core_exposure(const Robot &robot);
float robot_health(RobotKind kind);
enum class RobotHit { Ignored, Damage, Jammed, Defeated };
RobotHit hit_robot(Robot &robot,const Hit &hit,Vec3 attacker);
void highlight_robot(Robot &robot,float duration);
Detection detection(const Robot &robot);
std::string_view behavior_name(Behavior behavior);

class Navigation {
public:
    void bake(Bounds area,float y,RobotProfile kind,std::span<const Bounds> blockers,bool airborne);
    std::size_t route(Vec3 from,Vec3 to,std::span<Vec3> output,std::optional<Vec3> avoid={});
    bool contains(Vec3 point) const;
    std::optional<Vec3> snap(Vec3 point) const;
    bool supported(Vec3 point) const;
    Bounds area() const { return area_; }
private:
    int closest(Vec3 p) const;
    Vec3 center(int cell) const;
    Bounds area_{};
    float y_=0;
    int columns_=0,rows_=0;
    std::vector<unsigned char> links_;
    struct Frontier {int cell, cost, estimate;};
    std::vector<Frontier> frontier_;
    std::vector<int> parents_,costs_,reverse_;
    int cached_first_=-1,cached_last_=-1,cached_avoid_=-1;
};

RobotEvent update_robot(Robot &robot,Navigation &nav,PlayerContact player,const NoiseField &sound,
                        std::span<const Bounds> blockers,float dt,float sensor_dt);
} // namespace echo
