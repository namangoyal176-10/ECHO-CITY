#pragma once

#include "interiors.h"

namespace echo {

struct EchoTuning {
    float radius=25, duration=5, cooldown=10, energy=20, noise=18;
};

struct EchoUpgrades {
    float extra_range=0, extra_duration=0;
    float energy_discount=0, cooldown_discount=0, noise_discount=0;
    EchoTuning apply(EchoTuning base={}) const;
};

enum class ScanKind { Geometry, Enemy, Resource, Objective, Terminal, Door, Checkpoint, Secret };
enum class EchoResult { Activated, Cooling, LowEnergy };
struct ScanHit {
    Vec3 point;
    ScanKind kind;
    std::size_t id;
    std::string_view label;
    float distance=0;
    unsigned token=64;
};

class EchoVision {
public:
    static constexpr float sweep_seconds=.82f;
    EchoResult activate(OperatorState &player,Vec3 origin,EchoTuning tuning={});
    void cancel();
    bool step(float dt); // True on the transition from cooldown to ready.
    void record(ScanHit hit);
    float wave() const;
    float opacity() const;
    bool reached(const ScanHit &hit) const { return active() && hit.distance<=wave(); }
    bool active() const { return age_<sweep_seconds+tuning_.duration; }
    float cooldown() const { return cooldown_; }
    float age() const { return age_; }
    const EchoTuning &tuning() const { return tuning_; }
    Vec3 origin() const { return origin_; }
    std::span<const ScanHit> hits() const { return std::span(hits_).first(count_); }
private:
    EchoTuning tuning_{};
    Vec3 origin_{};
    float age_=100, cooldown_=0;
    std::array<ScanHit,96> hits_{};
    std::size_t count_=0;
};

class ScanIndex {
public:
    void build(std::span<const Action> actions);
    void reveal(EchoVision &echo,std::span<const Action> actions,const Expedition &expedition,float radius) const;
private:
    static constexpr int dimension=48;
    static int cell(float p);
    std::array<std::vector<std::size_t>,dimension*dimension> cells_;
};

} // namespace echo
