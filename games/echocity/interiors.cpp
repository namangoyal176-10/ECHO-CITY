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

float landing(unsigned floor) { return floor==0 ? ground_level:upper_level; }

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

Reply Expedition::apply(const Action &action,OperatorState &state,bool quiet) {
    if (action.kind==Use::Checkpoint) {
        const bool aster=mission==Mission::ReturnData, relay=quiet && nexus==NexusStage::ReturnModule;
        const bool forgotten=quiet && signal==SignalStage::ReturnFragment;
        if (!aster && !relay && !forgotten)
            return nexus==NexusStage::ReturnModule || signal==SignalStage::ReturnFragment ? Reply::Denied:Reply::Checkpoint;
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

    collected|=std::uint64_t{1}<<action.token;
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
    if (action.discover_site==shelter_index)
        expedition.collected|=std::uint64_t{1}<<south_shelter_token;
    return exploration.reveal(action.discover_site);
}

std::string_view mission_text(Mission stage) {
    switch(stage) {
        case Mission::FindCard: return "ASTER RECOVERY  /  Find the lab access card";
        case Mission::RecoverData: return "ASTER RECOVERY  /  Open the restricted archive and take the data module";
        case Mission::ReturnData: return "ASTER RECOVERY  /  Return the data module to a checkpoint";
        case Mission::Complete: return "ASTER RECOVERY COMPLETE  /  Data delivered";
    }
    return {};
}

std::string_view signal_text(SignalStage stage) {
    constexpr std::array<std::string_view,6> text{
        "THE FORGOTTEN SIGNAL / Trace Rainline transmission",
        "THE FORGOTTEN SIGNAL / Use Q near the tunnel relay",
        "THE FORGOTTEN SIGNAL / Recover a concealed access card",
        "THE FORGOTTEN SIGNAL / Unlock chamber and recover NEXUS fragment",
        "THE FORGOTTEN SIGNAL / Deliver the fragment to a checkpoint",
        "THE FORGOTTEN SIGNAL COMPLETE / Fragment delivered"};
    return text[static_cast<unsigned>(stage)];
}

std::string_view nexus_text(NexusStage stage) {
    switch(stage) {
        case NexusStage::ReachRelay: return "SILENT INFILTRATION  /  Reach Relay Freight";
        case NexusStage::RecoverModule: return "SILENT INFILTRATION  /  Break contact and recover NEXUS";
        case NexusStage::ReturnModule: return "SILENT INFILTRATION  /  Return NEXUS to a checkpoint";
        case NexusStage::Complete: return "SILENT INFILTRATION COMPLETE  /  NEXUS delivered";
    }
    return {};
}

std::optional<std::size_t> select_action(std::span<const Action> actions,const Expedition &state,Vec3 feet,
                                         float yaw,std::span<const Bounds> occluders) {
    const Vec3 head=feet+Vec3{0,1.25f,0};
    const Vec3 forward=lam::three::rotate({0,0,-1},{0,yaw,0});
    float best=std::numeric_limits<float>::infinity();
    std::optional<std::size_t> selected;
    for (std::size_t i=0;i<actions.size();++i) {
        const auto &action=actions[i];
        if (collectible(action.kind) && state.taken(action.token)) continue;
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
    stream << "ECHO_PROGRESS_3 " << p.expedition.collected << ' ' << p.expedition.buildings << ' '
           << static_cast<unsigned>(p.expedition.mission) << ' ' << p.expedition.recovered << ' '
           << p.expedition.health_supplies << ' ' << p.expedition.energy_supplies << ' '
           << p.exploration.discovered << ' ' << p.exploration.checkpoint_index << ' '
           << static_cast<unsigned>(p.expedition.nexus) << ' ' << static_cast<unsigned>(p.expedition.signal) << '\n';
    return stream.str();
}

std::optional<Progress> parse_progress(std::string_view text) {
    std::istringstream stream{std::string(text)};
    std::string version,extra;
    Progress p;
    unsigned state=0, nexus=0, signal=0;
    if (!(stream >> version >> p.expedition.collected >> p.expedition.buildings >> state >>
          p.expedition.recovered >> p.expedition.health_supplies >> p.expedition.energy_supplies >>
          p.exploration.discovered >> p.exploration.checkpoint_index) ||
        (version!="ECHO_PROGRESS_1" && version!="ECHO_PROGRESS_2" && version!="ECHO_PROGRESS_3") || state>static_cast<unsigned>(Mission::Complete) ||
        p.exploration.checkpoint_index>=landmarks.size() || !landmarks[p.exploration.checkpoint_index].checkpoint ||
        p.expedition.buildings>=(1u<<building_plans.size()) || p.exploration.discovered>=(1u<<landmarks.size()) ||
        p.expedition.health_supplies>64u || p.expedition.energy_supplies>64u || p.expedition.recovered>64u ||
        (version!="ECHO_PROGRESS_1" && (!(stream >> nexus) || nexus>static_cast<unsigned>(NexusStage::Complete))) ||
        (version=="ECHO_PROGRESS_3" && (!(stream >> signal) || signal>static_cast<unsigned>(SignalStage::Complete))) ||
        (stream >> extra)) return std::nullopt;
    p.expedition.signal=static_cast<SignalStage>(signal);
    p.expedition.nexus=static_cast<NexusStage>(nexus);
    p.expedition.mission=static_cast<Mission>(state);
    return p;
}

} // namespace echo
