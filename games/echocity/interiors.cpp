#include "interiors.h"

#include <algorithm>
#include <cmath>
#include <sstream>
#include <limits>

namespace echo {
namespace {

bool segment_hits(Vec3 origin,Vec3 delta,Bounds box) {
    const std::array r{origin.x,origin.y,origin.z}, d{delta.x,delta.y,delta.z};
    const std::array low{box.min.x,box.min.y,box.min.z},high{box.max.x,box.max.y,box.max.z};
    float nearest=0,furthest=.90f;
    for (std::size_t axis=0;axis<3;++axis) {
        if (std::abs(d[axis]) < .0001f) {
            if (r[axis]<low[axis] || r[axis]>high[axis]) return false;
            continue;
        }
        const auto a=(low[axis]-r[axis])/d[axis],b=(high[axis]-r[axis])/d[axis];
        nearest=std::max(nearest,std::min(a,b));
        furthest=std::min(furthest,std::max(a,b));
        if (nearest>furthest) return false;
    }
    return true;
}


} // namespace

InteriorLocation locate_interior(Vec3 p) {
    for (std::size_t i=0;i<building_plans.size();++i) {
        const auto &b=building_plans[i];
        if (std::abs(p.x-b.center.x)>b.width*.5f+.05f ||
            std::abs(p.z-b.center.z)>b.depth*.5f+.05f) continue;
        if (p.y<-.3f && b.basement) return {static_cast<int>(i),-1,true};
        if (p.y>=roof_level-.18f) return {static_cast<int>(i),2,false};
        return {static_cast<int>(i),p.y>=upper_level-.25f ? 1:0,true};
    }
    return {};
}

bool Expedition::visited(std::size_t building) const {
    return building<building_plans.size() && (buildings&(1u<<building))!=0;
}

bool Expedition::taken(unsigned token) const {
    return token<64u && (collected&(std::uint64_t{1}<<token))!=0;
}

bool Expedition::visit(InteriorLocation place) {
    if (place.building<0 || static_cast<std::size_t>(place.building)>=building_plans.size() ||
        !place.indoors || visited(static_cast<std::size_t>(place.building))) return false;
    buildings|=1u<<static_cast<unsigned>(place.building);
    return true;
}

bool collectible(Use kind) {
    return kind==Use::Health || kind==Use::Energy || kind==Use::Card || kind==Use::Data || kind==Use::Cache || kind==Use::Nexus || kind==Use::SignalCard || kind==Use::Fragment || kind==Use::DistrictCard;
}

bool operation_taken(const Expedition &state,Use kind) {
    if (kind==Use::CombatRifle) return state.operation.stage>=BlackoutStage::Clear;
    if (kind==Use::CombatModule) return state.operation.stage>=BlackoutStage::Disable;
    if (kind==Use::CombatPlasma) return state.arsenal.owns(Weapon::Plasma);
    return false;
}

bool Expedition::consume(Use kind,OperatorState &state) {
    if (kind==Use::Health && health_supplies>0 && state.health<100.f) {
        --health_supplies;
        state.health=std::min(100.f,state.health+45.f);
        return true;
    }
    if (kind==Use::Energy && energy_supplies>0 && state.energy<100.f) {
        --energy_supplies;
        state.energy=std::min(100.f,state.energy+65.f);
        state.exhausted=false;
        return true;
    }
    return false;
}

bool Expedition::enter_relay(Vec3 p) {
    if (nexus!=NexusStage::ReachRelay || p.x<42.f || p.x>71.f || p.z< -61.f || p.z> -28.f ||
        p.y<-.45f || p.y>1.2f) return false;
    nexus=NexusStage::RecoverModule;
    return true;
}

bool Expedition::reveal_route() {
    if (signal!=SignalStage::ScanRoute) return false;
    signal=SignalStage::FindCard;
    return true;
}

bool Expedition::award(unsigned token,unsigned credits) {
    if (token>=64 || taken(token)) return false;
    collected|=std::uint64_t{1}<<token;
    abilities.credits=std::min(16u,abilities.credits+credits);
    return true;
}

Reply Expedition::apply(const Action &action,OperatorState &state,bool quiet) {
    switch (action.kind) {
        case Use::CombatBrief: return operation.discover() ? Reply::Granted:Reply::Terminal;
        case Use::CombatRifle: return operation.recover(arsenal) ? Reply::Pickup:Reply::Denied;
        case Use::CombatModule: return operation.retrieve() ? Reply::Pickup:Reply::Denied;
        case Use::CombatDisable: return operation.disable() ? Reply::Granted:Reply::Denied;
        case Use::CombatPlasma:
            if (!allowed(action) || !arsenal.unlock(Weapon::Plasma)) return Reply::Denied;
            arsenal.reward(3);
            return Reply::Pickup;
        default: break;
    }
    if (action.kind==Use::BlackoutNotice || action.kind==Use::BlackoutPower) {
        if (!allowed(action)) return Reply::Denied;
        const unsigned token=action.kind==Use::BlackoutNotice ? blackout_notice:blackout_power;
        const bool first=!taken(token);
        collected|=std::uint64_t{1}<<token;
        return first ? Reply::Granted:Reply::Terminal;
    }
    if (action.kind==Use::RelayBrief || action.kind==Use::RelayMast) {
        if (!allowed(action)) return Reply::Denied;
        return award(action.kind==Use::RelayBrief ? above_brief:above_mast,1) ? Reply::Granted:Reply::Terminal;
    }
    if (action.kind==Use::Checkpoint) {
        const bool combat_complete=quiet && operation.upload(arsenal);
        const bool above=taken(above_transmission) && award(above_complete,2);
        const bool machine=quiet && taken(machine_data) && award(machine_complete,2);
        if (machine) {
            health_supplies=std::min(64u,health_supplies+1);
            energy_supplies=std::min(64u,energy_supplies+1);
        }
        const bool blackout=action.target==egress_checkpoint_index && taken(blackout_recorder) && !taken(blackout_complete);
        if (blackout) {
            collected|=std::uint64_t{1}<<blackout_complete;
            ++energy_supplies;
        }
        const bool aster=mission==Mission::ReturnData, relay=quiet && nexus==NexusStage::ReturnModule;
        const bool forgotten=quiet && signal==SignalStage::ReturnFragment;
        if (!aster && !relay && !forgotten)
            return (blackout || above || machine || combat_complete) ? Reply::Complete:(nexus==NexusStage::ReturnModule || signal==SignalStage::ReturnFragment || (taken(machine_data) && !taken(machine_complete)) || operation.stage==BlackoutStage::Return ? Reply::Denied:Reply::Checkpoint);
        if (aster) { mission=Mission::Complete; ++recovered; }
        if (relay) { nexus=NexusStage::Complete; ++recovered; }
        if (forgotten) { signal=SignalStage::Complete; ++recovered; }
        state.health=state.energy=100;
        state.exhausted=false;
        return Reply::Complete;
    }
    if (action.kind==Use::SignalRelay) {
        if (signal==SignalStage::Trace) { signal=SignalStage::ScanRoute; return Reply::Granted; }
        return Reply::Terminal;
    }
    if (action.kind==Use::Terminal) return Reply::Terminal;
    if (!collectible(action.kind) || action.token>=64u || taken(action.token) || !allowed(action)) return Reply::None;
    if (action.kind==Use::SignalCard && signal!=SignalStage::FindCard) return Reply::Denied;
    if (action.kind==Use::Fragment && signal!=SignalStage::RecoverFragment) return Reply::Denied;
    if (action.kind==Use::Nexus && (nexus!=NexusStage::RecoverModule || !quiet)) return Reply::Denied;
    if (action.kind==Use::Data && mission!=Mission::RecoverData) return Reply::Denied;
    if (action.kind==Use::Card && mission!=Mission::FindCard) return Reply::None;

    award(action.token,action.token==above_transmission || action.token==roof_cache ? 1u:0u);
    switch(action.kind) {
        case Use::Card: mission=Mission::RecoverData; return Reply::Granted;
        case Use::Data: mission=Mission::ReturnData; return Reply::Granted;
        case Use::Nexus: nexus=NexusStage::ReturnModule; return Reply::Granted;
        case Use::SignalCard: signal=SignalStage::RecoverFragment; return Reply::Granted;
        case Use::Fragment: signal=SignalStage::ReturnFragment; return Reply::Granted;
        case Use::Cache: ++recovered; break;
        case Use::Health: ++health_supplies; break;
        case Use::Energy: ++energy_supplies; break;
        default: break;
    }
    return Reply::Pickup;
}

bool discover_echo_site(Expedition &expedition,Exploration &exploration,const Action &action) {
    if (!action.discover_site) return false;
    if (action.discover_site==blackout_site_index) {
        if (!expedition.taken(blackout_power)) return false;
        expedition.collected|=std::uint64_t{1}<<blackout_scan;
    }
    if (action.discover_site==relay_archive_index) {
        if (!expedition.taken(above_hack)) return false;
        expedition.award(above_scan,0);
    }
    if (action.discover_site==combat_archive_index && !expedition.operation.scan()) return false;
    if (action.discover_site==machine_archive_index) {
        if (!expedition.taken(machine_power)) return false;
        expedition.award(machine_scan,0);
    }
    if (action.discover_site==shelter_index)
        expedition.collected|=std::uint64_t{1}<<south_shelter_token;
    return exploration.reveal(action.discover_site);
}

std::optional<std::size_t> select_action(std::span<const Action> actions,const Expedition &state,Vec3 feet,
                                         float yaw,std::span<const Bounds> occluders) {
    const Vec3 head=feet+Vec3{0,1.25f,0};
    const Vec3 forward=lam::three::rotate({0,0,-1},{0,yaw,0});
    float best=std::numeric_limits<float>::infinity();
    std::optional<std::size_t> selected;
    for (std::size_t i=0;i<actions.size();++i) {
        const auto &action=actions[i];
        if ((collectible(action.kind) && state.taken(action.token)) || operation_taken(state,action.kind)) continue;
        if ((action.kind==Use::CombatModule || action.kind==Use::CombatDisable) && !state.allowed(action)) continue;
        if ((action.signal_gate==1 && state.signal<SignalStage::FindCard) ||
            (action.kind==Use::SignalCard && state.signal<SignalStage::FindCard) ||
            (action.kind==Use::Fragment && state.signal<SignalStage::RecoverFragment)) continue;
        const Vec3 offset=action.point-head;
        float distance=lam::three::dot(offset,offset);
        if (std::abs(offset.y)>1.25f || distance>6.76f) continue;
        const float facing=lam::three::dot(forward,lam::three::normalized({offset.x,0,offset.z}));
        distance+=1.8f*(1.f-facing);
        if (distance>=best) continue;
        if (std::any_of(occluders.begin(),occluders.end(),[&](Bounds b) {
            const auto p=action.point;
            // The panel being operated is a valid target from either side.
            const bool own_panel=action.kind==Use::Door &&
                p.x>=b.min.x && p.x<=b.max.x && p.y>=b.min.y && p.y<=b.max.y && p.z>=b.min.z && p.z<=b.max.z;
            return !own_panel && segment_hits(head,offset,b);
        })) continue;
        best=distance;
        selected=i;
    }
    return selected;
}

bool Lift::at(unsigned floor) const { return !moving() && std::abs(platform-landing(floor))<.001f; }
bool Lift::moving() const { return std::abs(platform-landing(target))>.001f; }

bool Lift::on_car(Vec3 p) const {
    return p.x>shaft.min.x+.36f && p.x<shaft.max.x-.36f &&
           p.z>shaft.min.z+.34f && p.z<shaft.max.z-.34f && std::abs(platform-p.y)<.19f;
}

bool Lift::request(unsigned floor) {
    if (floor>1 || moving() || at(floor)) return false;
    target=floor;
    return true;
}

bool Lift::depart(Vec3 feet) { return on_car(feet) && request(target==0 ? 1u:0u); }

float Lift::step(float seconds,lam::three::CharacterBody &body) {
    if (!moving() || seconds<=0) return 0;
    const float prior=platform;
    const bool rider=on_car(body.feet);
    const float delta=std::clamp(landing(target)-platform,-1.55f*seconds,1.55f*seconds);
    platform+=delta;
    if (std::abs(landing(target)-platform)<.001f) platform=landing(target);
    if (rider) {
        body.feet.y+=platform-prior;
        body.velocity.y=0;
        body.grounded=true;
    }
    return platform-prior;
}

Bounds Lift::deck() const {
    return {{shaft.min.x,platform-.19f,shaft.min.z},{shaft.max.x,platform,shaft.max.z}};
}

Bounds Lift::landing_gate(unsigned floor) const {
    const float y=landing(floor);
    return {{shaft.max.x-.10f,y,shaft.min.z},{shaft.max.x+.16f,y+2.75f,shaft.max.z}};
}

Bounds Lift::car_gate() const {
    return {{shaft.max.x-.10f,platform,shaft.min.z},{shaft.max.x+.16f,platform+2.6f,shaft.max.z}};
}

std::string serialize_progress(const Progress &p) {
    std::ostringstream stream;
    stream << "ECHO_PROGRESS_7 " << p.expedition.collected << ' ' << p.expedition.buildings << ' '
           << static_cast<unsigned>(p.expedition.mission) << ' ' << p.expedition.recovered << ' '
           << p.expedition.health_supplies << ' ' << p.expedition.energy_supplies << ' '
           << p.exploration.discovered << ' ' << p.exploration.checkpoint_index << ' '
           << static_cast<unsigned>(p.expedition.nexus) << ' ' << static_cast<unsigned>(p.expedition.signal) << ' '
           << static_cast<unsigned>(p.expedition.tracked) << ' ' << p.expedition.abilities.credits << ' '
           << static_cast<unsigned>(p.expedition.abilities.equipped);
    for (const auto level:p.expedition.abilities.levels) stream << ' ' << level;
    const auto &kit=p.expedition.arsenal;
    stream << ' ' << kit.unlocked << ' ' << kit.salvage << ' ' << kit.cosmetics << ' '
           << weapon_index(kit.selected) << ' ' << kit.drawn;
    for (const auto &slot:kit.slots) stream << ' ' << slot.rounds << ' ' << slot.reserve << ' ' << slot.upgrades;
    stream << ' ' << static_cast<unsigned>(p.expedition.operation.stage) << ' ' << p.expedition.operation.defeated << '\n';
    return stream.str();
}

std::optional<Progress> parse_progress(std::string_view text) {
    std::istringstream stream{std::string(text)};
    std::string version,extra;
    Progress p;
    unsigned state=0, nexus=0, signal=0, tracked=0;
    constexpr std::array<std::string_view,7> formats{"ECHO_PROGRESS_1","ECHO_PROGRESS_2","ECHO_PROGRESS_3",
        "ECHO_PROGRESS_4","ECHO_PROGRESS_5","ECHO_PROGRESS_6","ECHO_PROGRESS_7"};
    if (!(stream>>version)) return {};
    const auto match=std::ranges::find(formats,version);
    if (match==formats.end()) return {};
    const std::size_t rev=static_cast<std::size_t>(match-formats.begin())+1;
    if (!(stream >> p.expedition.collected >> p.expedition.buildings >> state >>
          p.expedition.recovered >> p.expedition.health_supplies >> p.expedition.energy_supplies >>
          p.exploration.discovered >> p.exploration.checkpoint_index) ||
        state>static_cast<unsigned>(Mission::Complete) ||
        p.exploration.checkpoint_index>=landmarks.size() || !landmarks[p.exploration.checkpoint_index].checkpoint ||
        p.expedition.buildings>=(1u<<building_plans.size()) || p.exploration.discovered>=(1u<<landmarks.size()) ||
        p.expedition.health_supplies>64u || p.expedition.energy_supplies>64u || p.expedition.recovered>64u ||
        (rev>=2 && (!(stream >> nexus) || nexus>static_cast<unsigned>(NexusStage::Complete))) ||
        (rev>=3 && (!(stream >> signal) || signal>static_cast<unsigned>(SignalStage::Complete))) ||
        (rev>=4 && (!(stream >> tracked) || tracked>=rev))) return {};
    if (rev>=5) {
        unsigned equipped=0;
        if (!(stream>>p.expedition.abilities.credits>>equipped) || equipped>=ability_catalog.size()) return {};
        p.expedition.abilities.equipped=static_cast<Ability>(equipped);
        for (auto &level:p.expedition.abilities.levels) if (!(stream>>level)) return {};
        if (!p.expedition.abilities.valid()) return {};
    }
    if (rev>=7) {
        auto &kit=p.expedition.arsenal;
        auto &operation=p.expedition.operation;
        unsigned weapon=0,stage=0;
        if (!(stream>>kit.unlocked>>kit.salvage>>kit.cosmetics>>weapon>>kit.drawn) || weapon>=weapon_count) return {};
        kit.selected=static_cast<Weapon>(weapon);
        for (auto &slot:kit.slots) if (!(stream>>slot.rounds>>slot.reserve>>slot.upgrades)) return {};
        if (!(stream>>stage>>operation.defeated) || stage>static_cast<unsigned>(BlackoutStage::Complete)) return {};
        operation.stage=static_cast<BlackoutStage>(stage);
        if (!operation.valid() || !kit.valid() ||
            (operation.stage>=BlackoutStage::Clear && !kit.owns(Weapon::Pulse)) ||
            (operation.stage==BlackoutStage::Complete && !kit.owns(Weapon::Emp))) return {};
    }
    if (stream>>extra) return {};
    p.expedition.signal=static_cast<SignalStage>(signal);
    p.expedition.nexus=static_cast<NexusStage>(nexus);
    p.expedition.mission=static_cast<Mission>(state);
    p.expedition.tracked=static_cast<TrackedMission>(tracked);
    return p;
}

} // namespace echo
