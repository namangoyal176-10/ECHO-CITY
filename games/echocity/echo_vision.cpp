#include "echo_vision.h"

#include <algorithm>
#include <cmath>

namespace echo {

EchoTuning EchoUpgrades::apply(EchoTuning base) const {
    base.radius=std::clamp(base.radius+extra_range,1.f,60.f);
    base.duration=std::clamp(base.duration+extra_duration,1.f,15.f);
    base.energy=std::clamp(base.energy-energy_discount,1.f,100.f);
    base.cooldown=std::clamp(base.cooldown-cooldown_discount,1.f,60.f);
    base.noise=std::clamp(base.noise-noise_discount,0.f,60.f);
    return base;
}

EchoResult EchoVision::activate(OperatorState &player,Vec3 origin,EchoTuning tuning) {
    if (cooldown_>0 || active()) return EchoResult::Cooling;
    if (player.energy<tuning.energy) return EchoResult::LowEnergy;
    player.energy-=tuning.energy;
    player.recovery=std::max(player.recovery,1.30f);
    origin_=origin;
    tuning_=tuning;
    age_=0;
    cooldown_=std::max(tuning.cooldown,sweep_seconds+tuning.duration);
    count_=0;
    return EchoResult::Activated;
}

void EchoVision::cancel() {
    age_=100.f;
    count_=0;
}

bool EchoVision::step(float dt) {
    if (active()) age_+=dt;
    if (cooldown_<=0) return false;
    cooldown_=std::max(0.f,cooldown_-dt);
    return cooldown_==0;
}

float EchoVision::wave() const {
    return tuning_.radius*std::min(1.f,age_/sweep_seconds);
}

float EchoVision::opacity() const {
    return active() ? std::clamp(std::min(age_*12.f,(sweep_seconds+tuning_.duration-age_)*2.8f),0.f,1.f):0.f;
}

void EchoVision::record(ScanHit hit) {
    const auto delta=hit.point-origin_;
    const float squared=dot(delta,delta);
    if (squared>tuning_.radius*tuning_.radius || count_==hits_.size()) return;
    hit.distance=std::sqrt(squared);
    hits_[count_++]=hit;
}

int ScanIndex::cell(float p) {
    return std::clamp(static_cast<int>(std::floor((p+288.f)/12.f)),0,dimension-1);
}

void ScanIndex::build(std::span<const Action> actions) {
    for (auto &bucket:cells_) bucket.clear();
    for (std::size_t i=0;i<actions.size();++i) {
        const auto p=actions[i].point;
        cells_[static_cast<std::size_t>(cell(p.z)*dimension+cell(p.x))].push_back(i);
    }
}

void ScanIndex::reveal(EchoVision &echo,std::span<const Action> actions,const Expedition &expedition,float radius) const {
    const auto p=echo.origin();
    for (int z=cell(p.z-radius);z<=cell(p.z+radius);++z) {
        for (int x=cell(p.x-radius);x<=cell(p.x+radius);++x) {
            for (auto i:cells_[static_cast<std::size_t>(z*dimension+x)]) {
                const auto &a=actions[i];
                if ((collectible(a.kind) && expedition.taken(a.token)) || operation_taken(expedition,a.kind)) continue;
                if (a.discover_site==combat_archive_index &&
                    (expedition.operation.stage!=BlackoutStage::Scan || lam::three::dot(a.point-p,a.point-p)>18.f*18.f)) continue;
                if (a.kind==Use::CombatModule && !expedition.allowed(a)) continue;
                if ((a.discover_site==shelter_index || a.discover_site==blackout_site_index) && p.y>-1.4f)
                    continue;
                if (a.discover_site==relay_archive_index &&
                    (!expedition.taken(above_hack) || p.y<3.5f || std::abs(p.z+65.f)>12.f)) continue;
                if (a.discover_site==machine_archive_index &&
                    (!expedition.taken(machine_power) || p.y>2.6f || lam::three::dot(a.point-p,a.point-p)>16.f*16.f)) continue;
                if (a.kind==Use::Cache && a.token==machine_data && !expedition.allowed(a)) continue;
                if (a.kind==Use::Cache && a.token==above_transmission && !expedition.allowed(a)) continue;
                if (a.discover_site==blackout_site_index && !expedition.taken(blackout_power)) continue;
                if (a.kind==Use::Cache && a.token==blackout_recorder && !expedition.allowed(a)) continue;
                if ((a.signal_gate==1 && (expedition.signal==SignalStage::Trace || p.y>-1.4f)) ||
                    (a.signal_gate==2 && expedition.signal<SignalStage::FindCard) ||
                    (a.kind==Use::SignalCard && expedition.signal<SignalStage::FindCard) ||
                    (a.kind==Use::Fragment && expedition.signal<SignalStage::RecoverFragment)) continue;
                ScanKind kind=ScanKind::Terminal;
                switch (a.kind) {
                    case Use::Door: kind=a.signal_gate==1 ? ScanKind::Secret:ScanKind::Door; break;
                    case Use::Health: case Use::Energy: case Use::Cache: kind=ScanKind::Resource; break;
                    case Use::Card: case Use::DistrictCard: case Use::Data: case Use::Nexus: case Use::SignalCard:
                    case Use::SignalRelay: case Use::Fragment: case Use::RelayBrief: case Use::RelayMast: kind=ScanKind::Objective; break;
                    case Use::Checkpoint: kind=ScanKind::Checkpoint; break;
                    default: break;
                }
                if (a.discover_site) kind=ScanKind::Secret;
                echo.record({a.point,kind,i,a.label,0,collectible(a.kind) ? a.token:64u});
            }
        }
    }
}

} // namespace echo
