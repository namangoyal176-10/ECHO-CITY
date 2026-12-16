#pragma once

#include "combat.h"
#include "operations.h"
#include "exploration.h"

#include <optional>
#include <string>

namespace echo {

enum class Use : std::uint8_t { Door, CallLift, RideLift, Lights, Health, Energy, Card, Data, Cache, Terminal, Checkpoint, Nexus, SignalRelay, SignalCard, Fragment, DistrictCard, BlackoutNotice, BlackoutPower, Ladder, RelayBrief, RelayMast, Hack, CombatBrief, CombatRifle, CombatModule, CombatDisable, CombatPlasma, CombatSupply, TrainingReset };
enum class SignalStage : std::uint8_t { Trace, ScanRoute, FindCard, RecoverFragment, ReturnFragment, Complete };
enum class NexusStage : std::uint8_t { ReachRelay, RecoverModule, ReturnModule, Complete };
enum class Mission : std::uint8_t { FindCard, RecoverData, ReturnData, Complete };
enum class Reply : std::uint8_t { None, DoorOpen, DoorClose, Lift, Denied, Granted, Pickup, Terminal, Switch, Checkpoint, Complete };

inline constexpr float ground_level=.08f, upper_level=3.32f, roof_level=6.56f, basement_level=-3.32f;

struct BuildingPlan {
    std::string_view name;
    Vec3 center;
    float width,depth;
    bool lift,basement;
};

inline constexpr std::array building_plans{
    BuildingPlan{"Palewater Apartments",{-31,0,45},18,18,false,false},
    BuildingPlan{"Helix Corporate", {34,0,41},18,18,true,false},
    BuildingPlan{"Aster Research",{ -31,0,-50},24,20,false,true},
    BuildingPlan{"Relay Freight",{51,0,-47},17,18,false,false},
    BuildingPlan{"Afterlight Galleria",{-48,0,-25},18,18,true,false},
};

struct InteriorLocation {
    int building=-1;
    int floor=0; // -1 basement, 0 ground, 1 upper, 2 roof
    bool indoors=false;
};

InteriorLocation locate_interior(Vec3 feet);

struct Action {
    Use kind;
    Vec3 point;
    std::string_view label;
    std::string_view message{};
    std::size_t target=0;
    unsigned token=0;
    bool restricted=false;
    bool nexus_access=false;
    unsigned signal_gate=0; // 1 concealed route, 2 card reader
    unsigned required_token=64;
    unsigned discover_site=0;
    BlackoutStage required_combat=BlackoutStage::Locate;
};

inline constexpr unsigned quarantine_card=36, south_shelter_token=62;

inline constexpr unsigned blackout_notice=46, blackout_power=47, blackout_scan=48,
                          blackout_recorder=49, blackout_complete=50;
inline constexpr Vec3 blackout_dispatch_point{-7,1.3f,12}, blackout_power_point{15.1f,-2.72f,57.3f},
                      blackout_gate_point{47.9f,-2.85f,65.1f}, blackout_recorder_point{56.4f,-2.91f,65.8f};

inline constexpr unsigned above_brief=51, above_mast=52, above_hack=53, above_scan=54,
                          above_transmission=55, above_complete=56, service_power=57, roof_cache=58;
inline constexpr Vec3 relay_brief_point{12.5f,1.15f,-50.8f},relay_ladder_point{12.5f,0,-53.05f},
                      relay_mast_point{14.25f,4.6f,-56.2f},relay_terminal_point{15.85f,4.70f,-65.6f},
                      relay_archive_point{17.3f,4.70f,-65.6f},relay_cache_point{20.5f,4.33f,-65.6f};
inline constexpr unsigned machine_power=59, machine_scan=60, machine_data=61, machine_complete=63;
inline constexpr Vec3 machine_terminal{26.6f,1.15f,-52.15f}, machine_hatch{32.8f,1.15f,-53.9f},
                      machine_module{33.9f,1.04f,-56.5f};
inline constexpr Vec3 combat_brief{-13.6f,1.1f,-45.5f},combat_rifle{-15.1f,1.03f,-48.4f},
                      combat_hatch{-15.25f,1.15f,-58.25f},combat_module{-15.4f,.99f,-61.1f},
                      combat_disable{-12.6f,1.14f,-59.8f};
enum class TrackedMission : std::uint8_t { Aster, Infiltration, Signal, Blackout, Above, Machine, Operation };
inline constexpr std::array tracked_missions{TrackedMission::Aster,TrackedMission::Infiltration,
                                             TrackedMission::Signal,TrackedMission::Blackout,TrackedMission::Above,TrackedMission::Machine,TrackedMission::Operation};

struct Expedition {
    std::uint64_t collected=0;
    std::uint32_t buildings=0;
    Mission mission=Mission::FindCard;
    TrackedMission tracked=TrackedMission::Aster;
    AbilityProgress abilities;
    Arsenal arsenal;
    Blackout operation;
    NexusStage nexus=NexusStage::ReachRelay;
    SignalStage signal=SignalStage::Trace;
    unsigned recovered=0, health_supplies=0, energy_supplies=0;
    bool visited(std::size_t building) const;
    bool taken(unsigned token) const;
    bool visit(InteriorLocation place);
    bool has_card() const { return mission!=Mission::FindCard; }
    bool has_data() const { return mission==Mission::ReturnData; }
    bool enter_relay(Vec3 feet);
    bool reveal_route();
    bool allowed(const Action &action) const {
        if (operation.stage<action.required_combat) return false;
        if (action.required_token<64 && !taken(action.required_token)) return false;
        if (action.signal_gate==1) return signal>=SignalStage::FindCard;
        if (action.signal_gate==2) return signal>=SignalStage::RecoverFragment;
        return action.nexus_access ? nexus!=NexusStage::ReachRelay:(!action.restricted || has_card());
    }
    bool award(unsigned token,unsigned credits);
    bool consume(Use kind,OperatorState &operator_state);
    Reply apply(const Action &action,OperatorState &operator_state,bool quiet=true);
};

bool collectible(Use kind);
bool operation_taken(const Expedition &state,Use kind);
bool discover_echo_site(Expedition &expedition,Exploration &exploration,const Action &action);
inline constexpr Vec3 signal_relay{38.5f,-2.85f,67.85f};
std::optional<std::size_t> select_action(std::span<const Action> actions,const Expedition &state,Vec3 feet,
                                         float yaw,std::span<const Bounds> occluders);

struct Lift {
    // The shaft sits west of the building, alongside the ground and upper landings.
    Bounds shaft;
    float platform=ground_level;
    unsigned target=0;
    float upper=upper_level;

    bool at(unsigned floor) const;
    bool moving() const;
    bool on_car(Vec3 feet) const;
    bool request(unsigned floor);
    bool depart(Vec3 feet);
    float step(float seconds,lam::three::CharacterBody &body);
    Bounds deck() const;
    Bounds landing_gate(unsigned floor) const;
    Bounds car_gate() const;
private:
    float landing(unsigned floor) const { return floor==0 ? ground_level:upper; }
};

struct Progress {
    Expedition expedition;
    Exploration exploration;
};

std::string serialize_progress(const Progress &progress);
std::optional<Progress> parse_progress(std::string_view text);

} // namespace echo
