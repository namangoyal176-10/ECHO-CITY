#include "combat.h"

#include <algorithm>
#include <cmath>

namespace echo {
using namespace lam::three;

namespace {
constexpr unsigned finish_bit(Weapon weapon) {return 1u<<weapon_index(weapon);}
const WeaponSpec &spec(Weapon weapon) { return weapon_specs[weapon_index(weapon)]; }

float segment_fraction(Vec3 start,Vec3 delta,Bounds bounds) {
    const std::array origin{start.x,start.y,start.z}, movement{delta.x,delta.y,delta.z};
    const std::array low{bounds.min.x,bounds.min.y,bounds.min.z}, high{bounds.max.x,bounds.max.y,bounds.max.z};
    float enter=0,leave=1;
    for (std::size_t i=0;i<origin.size();++i) {
        if (std::abs(movement[i])<.00001f) {
            if (origin[i]<low[i] || origin[i]>high[i]) return 2.f;
            continue;
        }
        const auto a=(low[i]-origin[i])/movement[i], b=(high[i]-origin[i])/movement[i];
        enter=std::max(enter,std::min(a,b));
        leave=std::min(leave,std::max(a,b));
        if (enter>leave) return 2.f;
    }
    return enter;
}
}

bool Arsenal::owns(Weapon w) const {
    return weapon_index(w)<weapon_count && (unlocked & finish_bit(w))!=0;
}

bool Arsenal::unlock(Weapon w) {
    const auto i=weapon_index(w);
    if (i>=weapon_count || owns(w)) return false;
    if (!unlocked) selected=w;
    unlocked|=finish_bit(w);
    slots[i]={spec(w).capacity,spec(w).reserve/2,0};
    return true;
}

bool Arsenal::select(Weapon w) {
    if (!owns(w)) return false;
    selected=w;
    drawn=true;
    return true;
}

unsigned Arsenal::capacity(Weapon w) const {
    if (!owns(w)) return 0;
    const auto &slot=slots[weapon_index(w)];
    return spec(w).capacity+(slot.has(Upgrade::Capacity) ? std::max(1u,spec(w).capacity/3):0u);
}

unsigned Arsenal::refill(Weapon w,unsigned amount) {
    if (!owns(w)) return 0;
    auto &reserve=slots[weapon_index(w)].reserve;
    const unsigned added=std::min(amount,spec(w).reserve-reserve);
    reserve+=added;
    return added;
}

bool Arsenal::purchase(Weapon w,Upgrade upgrade) {
    if (!owns(w) || static_cast<unsigned>(upgrade)>3u || (upgrade==Upgrade::Utility && w!=Weapon::Emp)) return false;
    auto &slot=slots[weapon_index(w)];
    const unsigned cost=upgrade==Upgrade::Damage ? 4u:3u;
    if (slot.has(upgrade) || salvage<cost) return false;
    slot.upgrades|=1u<<static_cast<unsigned>(upgrade);
    salvage-=cost;
    return true;
}

bool Arsenal::buy_finish(Weapon w) {
    if (!owns(w) || cosmetics & finish_bit(w) || salvage<2) return false;
    salvage-=2;
    cosmetics|=finish_bit(w);
    return true;
}

void Arsenal::reward(unsigned amount) { salvage+=std::min(amount,99u-salvage); }

bool Arsenal::valid() const {
    if (unlocked>=1u<<weapon_count || salvage>99 || (cosmetics & ~unlocked)!=0 ||
        (unlocked ? !owns(selected):selected!=Weapon::Pulse || drawn)) return false;
    for (unsigned i=0;i<weapon_count;++i) {
        const auto w=static_cast<Weapon>(i);
        const auto &slot=slots[i];
        if (slot.rounds>capacity(w) || slot.reserve>(owns(w) ? spec(w).reserve:0u) ||
            slot.upgrades>(owns(w) ? (w==Weapon::Emp ? 15u:7u):0u)) return false;
    }
    return true;
}

bool Blackout::discover() {
    if (stage!=BlackoutStage::Locate) return false;
    stage=BlackoutStage::Recover;
    return true;
}
bool Blackout::recover(Arsenal &kit) {
    if (stage!=BlackoutStage::Recover) return false;
    kit.unlock(Weapon::Pulse);
    kit.select(Weapon::Pulse);
    kit.reward(3);
    stage=BlackoutStage::Clear;
    return true;
}
bool Blackout::guard_down(unsigned post) {
    if (stage!=BlackoutStage::Clear || post>=2 || (defeated & (1u<<post))) return false;
    defeated|=1u<<post;
    if (defeated==3) stage=BlackoutStage::Scan;
    return true;
}
bool Blackout::scan() {
    if (stage!=BlackoutStage::Scan) return false;
    stage=BlackoutStage::Retrieve;
    return true;
}
bool Blackout::retrieve() {
    if (stage!=BlackoutStage::Retrieve) return false;
    stage=BlackoutStage::Disable;
    return true;
}
bool Blackout::disable() {
    if (stage!=BlackoutStage::Disable) return false;
    stage=BlackoutStage::Return;
    return true;
}
bool Blackout::upload(Arsenal &kit) {
    if (stage!=BlackoutStage::Return) return false;
    kit.unlock(Weapon::Emp);
    kit.reward(6);
    stage=BlackoutStage::Complete;
    return true;
}
bool Blackout::valid() const {
    if (stage>BlackoutStage::Complete || defeated>3) return false;
    if (stage<BlackoutStage::Clear) return defeated==0;
    return stage>BlackoutStage::Clear ? defeated==3:defeated<3;
}

Trace cast_energy(Vec3 start,Vec3 end,std::span<const Bounds> solids,std::span<const Target> targets) {
    const auto delta=end-start;
    Trace result;
    for (const auto solid:solids) {
        const float t=segment_fraction(start,delta,solid);
        if (t<=result.fraction) result={t,{},true,false};
    }
    for (const auto &candidate:targets) {
        const float t=segment_fraction(start,delta,candidate.body);
        if (t>=result.fraction) continue;
        const float weak=candidate.core ? segment_fraction(start,delta,*candidate.core):2.f;
        result={t,candidate.id,false,weak<result.fraction};
    }
    return result;
}

bool Combat::begin_reload(const Arsenal &kit) {
    if (!kit.drawn || !kit.owns(kit.selected) || reload>0) return false;
    const auto &slot=kit.slots[weapon_index(kit.selected)];
    if (!slot.reserve || slot.rounds>=kit.capacity(kit.selected)) return false;
    loading=kit.selected;
    reload=spec(loading).reload*(slot.has(Upgrade::Reload) ? .74f:1.f);
    return true;
}

bool Combat::tick(Arsenal &kit,float dt) {
    cooldown=std::max(0.f,cooldown-dt);
    kick=std::max(0.f,kick-.68f*dt);
    if (reload<=0) return false;
    reload=std::max(0.f,reload-dt);
    if (reload>0 || !kit.drawn || loading!=kit.selected) return false;
    auto &slot=kit.slots[weapon_index(loading)];
    const unsigned transferred=std::min(slot.reserve,kit.capacity(loading)-slot.rounds);
    slot.rounds+=transferred;
    slot.reserve-=transferred;
    return true;
}

Trigger Combat::fire(Arsenal &kit,Vec3 start,Vec3 direction) {
    if (!kit.drawn || !kit.owns(kit.selected) || cooldown>0.f || dot(direction,direction)<.01f) return Trigger::None;
    if (reload>0.f) return Trigger::None;
    auto &slot=kit.slots[weapon_index(kit.selected)];
    if (!slot.rounds) {
        if (begin_reload(kit)) return Trigger::Reloading;
        cooldown=.36f;
        return Trigger::Dry;
    }
    const auto &rule=spec(kit.selected);
    const auto free=std::ranges::count_if(bolts,[](const Bolt &bolt){return bolt.ttl<=0;});
    if (free<static_cast<std::ptrdiff_t>(rule.pellets)) return Trigger::None;
    --slot.rounds;
    cooldown=rule.interval;
    kick=rule.kick;
    const auto forward=normalized(direction);
    const auto side=normalized({-forward.z,0,forward.x});
    constexpr std::array offsets{-1.5f,-.45f,.45f,1.5f};
    unsigned pellet=0;
    for (auto &bolt:bolts) {
        if (bolt.ttl>0) continue;
        const Vec3 path=rule.pellets==1 ? forward:normalized(forward+side*(offsets[pellet]*.052f)+Vec3{0,(pellet%2 ? .026f:-.02f),0});
        bolt={start,path*rule.speed,rule.range/rule.speed,rule.damage*(slot.has(Upgrade::Damage) ? 1.22f:1.f),
              rule.shutdown*(slot.has(Upgrade::Utility) ? 1.45f:1.f),kit.selected};
        if (++pellet==rule.pellets) break;
    }
    return Trigger::Fired;
}

std::optional<Hit> Combat::advance(Bolt &bolt,float dt,std::span<const Bounds> solids,std::span<const Target> targets) {
    if (bolt.ttl<=0 || dt<=0) return {};
    const auto delta=bolt.velocity*std::min(dt,bolt.ttl);
    const auto trace=cast_energy(bolt.point,bolt.point+delta,solids,targets);
    bolt.point=bolt.point+delta*trace.fraction;
    bolt.ttl=trace.blocked || trace.target ? 0.f:std::max(0.f,bolt.ttl-dt);
    if (trace.target || trace.blocked)
        return Hit{trace.target.value_or(static_cast<std::size_t>(-1)),bolt.point,bolt.weapon,bolt.damage,bolt.shutdown,trace.core};
    return {};
}
} // namespace echo
