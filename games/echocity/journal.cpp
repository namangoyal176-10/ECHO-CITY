#include "journal.h"

#include <algorithm>
#include <cmath>

namespace echo {
namespace {
std::optional<Vec3> action_point(std::span<const Action> actions,Use kind) {
    const auto found=std::ranges::find(actions,kind,&Action::kind);
    return found!=actions.end() ? std::optional{found->point}:std::nullopt;
}
}

std::string_view journal_title(TrackedMission mission) {
    return std::array<std::string_view,7>{"ASTER RECOVERY","SILENT INFILTRATION","THE FORGOTTEN SIGNAL","BLACKOUT RELAY","ABOVE THE SILENCE","THE MACHINE HUNT","OPERATION BLACKOUT"}
        [static_cast<std::size_t>(mission)];
}

Objective journal_objective(TrackedMission mission,const Expedition &state,const Exploration &map,
                            std::span<const Action> actions,bool practice) {
    if (practice) mission=TrackedMission::Aster;
    const auto target=[&](Use kind){ return action_point(actions,kind); };
    const auto return_point=practice ? target(Use::Checkpoint):std::optional{map.respawn()};
    switch (mission) {
        case TrackedMission::Aster:
            switch(state.mission) {
                case Mission::FindCard: return {practice ? "Find the practice access card":"Find the Aster access card",target(Use::Card)};
                case Mission::RecoverData: return {"Use the access card to reach the data module",target(Use::Data)};
                case Mission::ReturnData: return {"Deliver the module at a checkpoint",return_point};
                case Mission::Complete: return {"Data delivered",{}};
            }
            break;
        case TrackedMission::Infiltration:
            switch(state.nexus) {
                case NexusStage::ReachRelay: return {"Follow Relay Avenue to the freight perimeter",Vec3{53,0,-30}};
                case NexusStage::RecoverModule: return {"Break contact, then recover the NEXUS module",target(Use::Nexus)};
                case NexusStage::ReturnModule: return {"Deliver NEXUS without being detected",return_point};
                case NexusStage::Complete: return {"NEXUS delivered",{}};
            }
            break;
        case TrackedMission::Signal:
            switch(state.signal) {
                case SignalStage::Trace: return {"Descend Rainline stairs and decode the relay",target(Use::SignalRelay)};
                case SignalStage::ScanRoute: return {"Use Echo Vision near the underground relay",target(Use::SignalRelay)};
                case SignalStage::FindCard: return {"Follow the concealed passage to its access card",target(Use::SignalCard)};
                case SignalStage::RecoverFragment: return {"Open the archive and recover the signal fragment",target(Use::Fragment)};
                case SignalStage::ReturnFragment: return {"Deliver the fragment at a checkpoint",return_point};
                case SignalStage::Complete: return {"Signal fragment delivered",{}};
            }
            break;
        case TrackedMission::Blackout:
            if (!state.taken(blackout_notice)) return {"Read the emergency dispatch at Meridian Gate",blackout_dispatch_point};
            if (!state.taken(blackout_power)) return {"Descend Rainline and restore power at the concourse",blackout_power_point};
            if (!state.taken(blackout_scan)) return {"Follow amber conduit. Scan the alcove beyond the tunnel partition",Vec3{43,-4,65}};
            if (!state.taken(blackout_recorder)) return {"Open the service hatch. Evade the Sentinel and recover the recorder",blackout_gate_point};
            if (!state.taken(blackout_complete)) return {"Climb the escape stairs and use the egress checkpoint",landmarks[egress_checkpoint_index].location};
            return {"Recorder delivered. Rainline shortcut mapped.",{}};
        case TrackedMission::Above:
            if (!state.taken(above_brief)) return {"Read the restricted communications dispatch in Signal Heights",relay_brief_point};
            if (!state.taken(above_mast)) return {"Climb the amber ladder and inspect the mast",relay_mast_point};
            if (!state.taken(above_hack)) return {"Jump the rooftop gap, break surveillance, and hack the relay",relay_terminal_point};
            if (!state.taken(above_scan)) return {"Scan the east maintenance wall with Echo Vision",relay_archive_point};
            if (!state.taken(above_transmission)) return {"Open the archive and recover the NEXUS transmission",relay_cache_point};
            if (!state.taken(above_complete)) return {"Upload the NEXUS transmission at a checkpoint",return_point};
            return {"Transmission uploaded",{} };
        case TrackedMission::Machine:
            if (!state.taken(machine_power)) return {"Find and reroute the disabled dispatch terminal in Signal Heights",machine_terminal};
            if (!state.taken(machine_scan)) return {"Use Echo Vision to trace the protected archive",machine_hatch};
            if (!state.taken(machine_data)) return {"Open the archive and recover the patrol data",machine_module};
            if (!state.taken(machine_complete))
                return {"Break pursuit and upload at a checkpoint",landmarks[machine_checkpoint_index].location};
            return {"Patrol data delivered",{} };
        case TrackedMission::Operation:
            switch (state.operation.stage) {
                case BlackoutStage::Locate: return {"Find the abandoned Watchline annex",combat_brief};
                case BlackoutStage::Recover: return {"Recover the ECHO-X1 from the equipment cradle",combat_rifle};
                case BlackoutStage::Clear: return {"Fire from cover and disable both annex guards",Vec3{-11,0,-55}};
                case BlackoutStage::Scan: return {"Scan the power vault with Echo Vision",combat_hatch};
                case BlackoutStage::Retrieve: return {"Open the hatch and recover its power module",combat_module};
                case BlackoutStage::Disable: return {"Use the NEXUS security disconnect",combat_disable};
                case BlackoutStage::Return: return {"Escape to a checkpoint and upload",landmarks[combat_checkpoint_index].location};
                case BlackoutStage::Complete: return {"NEXUS security disabled. THUNDER recovered.",{}};
            }
            break;
    }
    return {};
}

Vec3 navigation_point(Vec3 feet,Vec3 destination) {
    if (destination.y<-1.5f && feet.y>=-1.5f && destination.z<100 && destination.z>=44)
        return {18,0,43.5f};
    if (feet.y<-1.5f && feet.z<100 && destination.y>=-1.5f) {
        if (destination.x>53 && destination.x<56 && destination.z>=46 && destination.z<50 && feet.x>47)
            return {54,-4,61.8f};
        return {18,-4,54.f};
    }
    return destination;
}

float objective_distance(Vec3 from,Vec3 to) {
    const auto offset=to-from;
    return std::sqrt(dot(offset,offset));
}

} // namespace echo
