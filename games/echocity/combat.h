#pragma once

#include "gameplay.h"

#include <array>
#include <cstdint>
#include <optional>
#include <string_view>

namespace echo {
using lam::three::Bounds;
using lam::three::Vec3;

enum class Weapon : std::uint8_t { Pulse, Plasma, Emp, Shadow, Phantom, Void, NexusDestroyer };
enum class Upgrade : std::uint8_t { Capacity, Reload, Damage, Utility };
inline constexpr unsigned weapon_count=3;
constexpr unsigned weapon_index(Weapon w) { return static_cast<unsigned>(w); }

struct WeaponSpec {
    std::string_view name;
    unsigned capacity, reserve;
    float reload, interval, speed, range, damage, shutdown, kick;
    unsigned pellets;
};

inline constexpr std::array weapon_specs{
    WeaponSpec{"ECHO-X1",16,64,1.15f,.19f,53.f,48.f,24.f,0.f,.026f,1},
    WeaponSpec{"INFERNO",6,30,1.48f,.68f,24.f,19.f,17.f,0.f,.077f,4},
    WeaponSpec{"THUNDER",3,12,1.72f,1.28f,31.f,29.f,18.f,3.8f,.052f,1}
};

struct WeaponSlot {
    unsigned rounds=0,reserve=0,upgrades=0;
    bool has(Upgrade upgrade) const { return (upgrades & (1u<<static_cast<unsigned>(upgrade)))!=0; }
};

struct Arsenal {
    std::array<WeaponSlot,weapon_count> slots{};
    unsigned unlocked=0, salvage=0, cosmetics=0;
    Weapon selected=Weapon::Pulse;
    bool drawn=false;
    bool owns(Weapon weapon) const;
    bool unlock(Weapon weapon);
    bool select(Weapon weapon);
    unsigned capacity(Weapon weapon) const;
    unsigned refill(Weapon weapon,unsigned amount);
    bool purchase(Weapon weapon,Upgrade upgrade);
    bool buy_finish(Weapon weapon);
    void reward(unsigned amount);
    bool valid() const;
};

enum class BlackoutStage : std::uint8_t { Locate, Recover, Clear, Scan, Retrieve, Disable, Return, Complete };
struct Blackout {
    BlackoutStage stage=BlackoutStage::Locate;
    unsigned defeated=0;
    bool discover();
    bool recover(Arsenal &arsenal);
    bool guard_down(unsigned post);
    bool scan();
    bool retrieve();
    bool disable();
    bool upload(Arsenal &arsenal);
    bool valid() const;
};

struct Target {
    std::size_t id;
    Bounds body;
    std::optional<Bounds> core;
};
struct Hit {
    std::size_t id;
    Vec3 point;
    Weapon weapon;
    float damage,shutdown;
    bool core;
};

struct Bolt {
    Vec3 point{},velocity{};
    float ttl=0,damage=0,shutdown=0;
    Weapon weapon=Weapon::Pulse;
};

struct Trace {
    float fraction=1.f;
    std::optional<std::size_t> target;
    bool blocked=false,core=false;
};
Trace cast_energy(Vec3 start,Vec3 end,std::span<const Bounds> solids,std::span<const Target> targets);

enum class Trigger { None, Fired, Dry, Reloading };
struct Combat {
    static constexpr std::size_t pool_size=64;
    std::array<Bolt,pool_size> bolts{};
    float cooldown=0.f,reload=0.f,kick=0.f;
    Weapon loading=Weapon::Pulse;
    bool begin_reload(const Arsenal &kit);
    bool tick(Arsenal &kit,float dt);
    void cancel_reload() { reload=0; }
    Trigger fire(Arsenal &kit,Vec3 start,Vec3 direction);
    std::optional<Hit> advance(Bolt &bolt,float dt,std::span<const Bounds> solids,std::span<const Target> targets);
};

} // namespace echo
