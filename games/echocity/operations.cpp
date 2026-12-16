#include "operations.h"

#include <algorithm>
#include <cmath>

namespace echo {
namespace {
using namespace lam::three;

bool clear_path(Vec3 start,Vec3 end,const CharacterSettings &settings,std::span<const Bounds> solids) {
    const auto delta=end-start;
    const auto lost=delta-sweep_character_box(start,settings.radius,settings.standing_height,delta,solids);
    return dot(lost,lost)<.000025f;
}

bool supported(Vec3 feet,const CharacterSettings &settings,std::span<const Bounds> solids) {
    constexpr Vec3 down{0,-.22f,0};
    return sweep_character_box(feet,settings.radius,settings.standing_height,down,solids).y>down.y+.001f;
}

float surface_at(Vec3 point,float low,float high,std::span<const Bounds> solids) {
    float highest=low;
    for (const auto box:solids) {
        if (point.x>box.min.x && point.x<box.max.x && point.z>box.min.z && point.z<box.max.z &&
            box.max.y>highest && box.max.y<=high) highest=box.max.y;
    }
    return highest;
}

Vec3 interpolate(Vec3 a,Vec3 b,float fraction) {return a+(b-a)*fraction;}
}

bool AbilityProgress::upgrade(Ability ability) {
    const auto i=ability_index(ability);
    if (i>=levels.size()) return false;
    const auto &rule=ability_catalog[i];
    const unsigned price=rule.cost+levels[i];
    if (levels[i]>=rule.maximum || credits<price) return false;
    credits-=price;
    ++levels[i];
    return true;
}

bool AbilityProgress::equip(Ability ability) {
    const auto i=ability_index(ability);
    if (i>=levels.size() || !ability_catalog[i].active || !levels[i]) return false;
    equipped=ability;
    return true;
}

bool AbilityProgress::valid() const {
    const auto selected=ability_index(equipped);
    if (credits>16 || selected>=3 || !levels[selected] || levels[0]!=1 || levels[1]!=1) return false;
    for (std::size_t i=0;i<levels.size();++i)
        if (levels[i]>ability_catalog[i].maximum) return false;
    return true;
}

bool SuitAbilities::tick(float dt) {
    const bool was_active=shield>0;
    shield=std::max(0.f,shield-dt);
    for (auto &time:cooldown) time=std::max(0.f,time-dt);
    return was_active && shield==0;
}

OperationEvent SuitAbilities::activate(Ability ability,const AbilityProgress &progress,OperatorState &player) {
    const auto i=ability_index(ability);
    if (i>=cooldown.size()) return OperationEvent::Invalid;
    if (!progress.levels[i]) return OperationEvent::Locked;
    const auto &rule=ability_catalog[i];
    if (cooldown[i]>0) return OperationEvent::Cooling;
    if (player.energy<rule.energy) return OperationEvent::LowEnergy;
    player.energy-=rule.energy;
    player.recovery=std::max(player.recovery,rule.duration);
    cooldown[i]=rule.cooldown;
    if (ability==Ability::Shield) shield=rule.duration+.8f*static_cast<float>(progress.levels[i]-1u);
    return OperationEvent::Accepted;
}

float SuitAbilities::protection(const AbilityProgress &progress) const {
    if (shield<=0) return 1.f;
    return progress.levels[ability_index(Ability::Shield)]==2 ? .25f:.38f;
}

void Circuit::start(unsigned difficulty,unsigned seed) {
    difficulty=std::min(difficulty,2u);
    length=3+difficulty;
    cursor=0;
    attempts=3-difficulty/2;
    reveal=2.0f+.38f*static_cast<float>(difficulty);
    remaining=20.f-2.f*static_cast<float>(difficulty);
    for (unsigned i=0;i<length;++i) {
        seed=seed*1664525u+1013904223u;
        pattern[i]=(seed>>24)%4u;
        if (i && pattern[i]==pattern[i-1]) pattern[i]=(pattern[i]+1)%4u;
    }
    active=true;
}

bool Circuit::tick(float dt) {
    if (!active) return false;
    const float passed=std::max(0.f,dt-reveal);
    reveal=std::max(0.f,reveal-dt);
    remaining=std::max(0.f,remaining-passed);
    if (remaining>0) return false;
    active=false;
    return true;
}

Circuit::Result Circuit::press(unsigned glyph) {
    if (!active || reveal>0 || glyph>=4) return Result::Waiting;
    if (glyph!=pattern[cursor]) {
        cursor=0;
        if (--attempts==0) {
            active=false;
            return Result::Failed;
        }
        reveal=1.4f;
        return Result::Mismatch;
    }
    if (++cursor<length) return Result::Correct;
    active=false;
    return Result::Solved;
}

bool Parkour::start_ladder(const Ladder &ladder,CharacterBody &body,bool descending,
                          const CharacterSettings &settings,std::span<const Bounds> solids) {
    if (state!=Traversal::Ground || !body.grounded) return false;
    const auto entry=descending ? ladder.landing:ladder.base;
    if (dot(entry-body.feet,entry-body.feet)>1.7f*1.7f || std::abs(entry.y-body.feet.y)>.38f) return false;
    const auto exit=descending ? ladder.base:ladder.landing;
    if (!supported(exit,settings,solids) || !clear_path(body.feet,entry,settings,solids) ||
        !clear_path(entry,ladder.corner,settings,solids) || !clear_path(ladder.corner,exit,settings,solids)) return false;
    begin=body.feet;
    corner=ladder.corner;
    end=exit;
    if (!clear_path(body.feet,ladder.corner,settings,solids)) return false;
    state=Traversal::Ladder;
    age=0;
    duration=std::max(.8f,std::abs(ladder.corner.y-ladder.base.y)/2.1f);
    body.velocity={};
    return true;
}

bool Parkour::start_obstacle(CharacterBody &body,const CharacterSettings &s,float yaw,std::span<const Bounds> solids) {
    if (state!=Traversal::Ground || body.crouched || (!body.grounded && body.velocity.y>5.f)) return false;
    const Vec3 forward=rotate({0,0,-1},{0,yaw,0});
    const auto feet=body.feet;
    const float step=s.radius+.38f;
    const auto wall=sweep_character_box(feet,s.radius,s.standing_height,forward*step,solids);
    const float distance=dot(wall,forward);
    if (distance>=step-.016f) return false;
    const auto contact=feet+forward*(distance+s.radius+.10f);
    constexpr float absent=-10000.f;
    const float top=surface_at(contact,feet.y+.32f,feet.y+(body.grounded ? 1.32f:1.5f),solids);
    if (top<=feet.y+.32f) return false;
    const Vec3 rim{feet.x+forward.x*(distance+.03f),top+.017f,feet.z+forward.z*(distance+.03f)};
    const Vec3 landing=rim+forward*(s.radius*2.f+.22f);
    if (!clear_path(feet,rim,s,solids)) {
        // Raise clear of the face before moving toward the top.
        const Vec3 raised{feet.x,top+.017f,feet.z};
        if (!clear_path(feet,raised,s,solids) || !clear_path(raised,rim,s,solids)) return false;
    }
    const auto far=rim+forward*1.52f;
    const float floor=surface_at(far,absent,top+.04f,solids);
    if (body.grounded && top-feet.y<=1.12f && floor>feet.y-.65f && floor<top-.24f) {
        const Vec3 destination{far.x,floor+.017f,far.z};
        const Vec3 raised{feet.x,top+.06f,feet.z};
        const Vec3 above{far.x,top+.06f,far.z};
        if (!clear_path(feet,raised,s,solids) || !clear_path(raised,above,s,solids) ||
            !clear_path(above,destination,s,solids) || !supported(destination,s,solids)) return false;
        begin=feet;
        corner=raised;
        end=above;
        direction=destination;
        state=Traversal::Vault;
        age=0;
        duration=.49f;
    } else {
        if (!clear_path(rim,landing,s,solids) || !supported(landing,s,solids)) return false;
        const Vec3 hang{feet.x,std::max(feet.y,top-.88f),feet.z};
        if (!clear_path(feet,hang,s,solids)) return false;
        body.feet=hang;
        corner={hang.x,top+.017f,hang.z};
        end=landing;
        state=Traversal::Hang;
        age=0;
    }
    body.velocity={};
    return true;
}

bool Parkour::mantle(CharacterBody &body,const CharacterSettings &s,std::span<const Bounds> solids) {
    if (state!=Traversal::Hang || !clear_path(body.feet,corner,s,solids) ||
        !clear_path(corner,end,s,solids) || !supported(end,s,solids)) return false;
    begin=body.feet;
    age=0;
    duration=.55f;
    state=Traversal::Mantle;
    return true;
}

void Parkour::boost(Traversal mode,Vec3 heading,float seconds) {
    if (mode!=Traversal::Slide && mode!=Traversal::Dodge) return;
    if (seconds<=0 || heading.x*heading.x+heading.z*heading.z<.0001f) return;
    state=mode;
    direction=normalized({heading.x,0,heading.z});
    duration=seconds;
    age=0;
}

MovementEvents Parkour::step_boost(OperatorState &player,CharacterBody &body,CharacterSettings settings,
                                  float dt,std::span<const Bounds> solids,Vec3 respawn,float protection) {
    if (state!=Traversal::Slide && state!=Traversal::Dodge) return {};
    const bool slide=state==Traversal::Slide;
    const float t=std::clamp(age/duration,0.f,1.f);
    const float speed=slide ? std::lerp(8.1f,2.9f,t):std::lerp(11.f,7.f,t);
    const CharacterInput input{.right=direction.x,.forward=-direction.z,.crouch=slide || body.crouched};
    settings.acceleration=settings.braking=settings.step_height=0;
    settings.walk_speed=settings.crouch_speed=speed;
    age+=dt;
    auto events=update_operator(player,body,settings,input,0,dt,solids,respawn,protection);
    if (age>=duration || !body.grounded || dot(body.velocity,direction)<1.f) *this={};
    return events;
}

bool Parkour::tick(CharacterBody &body,const CharacterSettings &s,float dt,bool drop,std::span<const Bounds> solids) {
    if (!guided()) return false;
    if (drop) {
        state=Traversal::Ground;
        body.grounded=false;
        return false;
    }
    if (state==Traversal::Hang) return true;
    age+=dt;
    const float progress=std::clamp(age/duration,0.f,1.f);
    Vec3 next;
    if (state==Traversal::Vault && progress>.78f) {
        next=interpolate(end,direction,(progress-.78f)/.22f);
    } else {
        const float t=state==Traversal::Vault ? progress/.78f:progress;
        const float first=state==Traversal::Ladder ?
            std::clamp(std::abs(corner.y-begin.y)/(std::abs(end.y-begin.y)+.01f),.22f,.81f):.55f;
        next=t<first ? interpolate(begin,corner,t/first):interpolate(corner,end,(t-first)/(1.f-first));
    }
    if (!clear_path(body.feet,next,s,solids)) {
        state=Traversal::Ground;
        body.grounded=false;
        return false;
    }
    body.feet=next;
    body.grounded=false;
    body.velocity={};
    if (progress==1.f) {
        state=Traversal::Ground;
        body.grounded=supported(next,s,solids);
    }
    return true;
}

} // namespace echo
