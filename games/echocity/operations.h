#pragma once

#include "gameplay.h"
#include <array>
#include <cstdint>
#include <string_view>

namespace echo {

enum class Ability : std::uint8_t { Dodge, Slide, Shield, EchoRange, EchoEfficiency, EchoDuration, Count };
enum class OperationEvent { Accepted, Locked, Cooling, LowEnergy, Invalid };

struct AbilityDefinition {
    std::string_view name;
    float energy,duration,cooldown;
    unsigned maximum,cost;
    bool active;
};

inline constexpr std::array ability_catalog{
    AbilityDefinition{"DODGE",12,.21f,1.35f,1,0,true},
    AbilityDefinition{"SLIDE",6,.56f,1.05f,1,0,true},
    AbilityDefinition{"ENERGY SHIELD",24,3.2f,11.f,2,1,true},
    AbilityDefinition{"ECHO RANGE",0,0,0,1,1,false},
    AbilityDefinition{"ECHO EFFICIENCY",0,0,0,1,1,false},
    AbilityDefinition{"ECHO DURATION",0,0,0,1,1,false},
};
inline constexpr std::size_t ability_index(Ability ability) {return static_cast<std::size_t>(ability);}
static_assert(ability_catalog.size()==ability_index(Ability::Count));

struct AbilityProgress {
    std::array<unsigned,ability_catalog.size()> levels{1,1,0,0,0,0};
    unsigned credits=0;
    Ability equipped=Ability::Dodge;
    bool upgrade(Ability ability);
    bool equip(Ability ability);
    bool valid() const;
};

struct SuitAbilities {
    std::array<float,3> cooldown{};
    float shield=0;
    bool tick(float dt);
    OperationEvent activate(Ability ability,const AbilityProgress &progress,OperatorState &player);
    float protection(const AbilityProgress &progress) const;
};

struct Circuit {
    unsigned length=0,cursor=0,attempts=0;
    std::array<unsigned,6> pattern{};
    float reveal=0, remaining=0;
    bool active=false;
    void start(unsigned difficulty,unsigned seed);
    bool tick(float dt);
    enum class Result { Waiting, Correct, Mismatch, Failed, Solved };
    Result press(unsigned glyph);
};

enum class Traversal : std::uint8_t { Ground,Ladder,Hang,Mantle,Vault,Slide,Dodge };
struct Ladder {
    lam::three::Vec3 base,corner,landing;
};
struct Parkour {
    Traversal state=Traversal::Ground;
    float age=0,duration=0;
    lam::three::Vec3 begin{},corner{},end{},direction{};

    bool start_ladder(const Ladder &ladder,lam::three::CharacterBody &body,bool descending,
                      const lam::three::CharacterSettings &settings,std::span<const lam::three::Bounds> solids);
    bool start_obstacle(lam::three::CharacterBody &body,const lam::three::CharacterSettings &settings,
                        float yaw,std::span<const lam::three::Bounds> solids);
    bool mantle(lam::three::CharacterBody &body,const lam::three::CharacterSettings &settings,
                std::span<const lam::three::Bounds> solids);
    void boost(Traversal mode,lam::three::Vec3 heading,float seconds);
    MovementEvents step_boost(OperatorState &player,lam::three::CharacterBody &body,lam::three::CharacterSettings settings,
                              float dt,std::span<const lam::three::Bounds> solids,lam::three::Vec3 respawn,float protection);
    bool tick(lam::three::CharacterBody &body,const lam::three::CharacterSettings &settings,
              float dt,bool drop,std::span<const lam::three::Bounds> solids);
    bool guided() const { return state>=Traversal::Ladder && state<=Traversal::Vault; }
};

} // namespace echo
