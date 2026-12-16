#pragma once

#include <array>
#include <cstdint>
#include <optional>
#include <string>
#include <string_view>

namespace echo {

enum class CharacterId : std::uint8_t { Raven, Ghost, Titan, Nova, Volt, Aura };
enum class AbilityProfile : std::uint8_t { Balanced, Stealth, Guardian, Precision, Technology, Support };

struct CharacterDefinition {
    CharacterId id;
    std::string_view name;
    AbilityProfile abilities;
    std::string_view rig;
    std::string_view asset;
};

inline constexpr std::array characters{
    CharacterDefinition{CharacterId::Raven,"Raven",AbilityProfile::Balanced,"humanoid-17","characters/raven.glb"},
    CharacterDefinition{CharacterId::Ghost,"Ghost",AbilityProfile::Stealth,"humanoid-17",{}},
    CharacterDefinition{CharacterId::Titan,"Titan",AbilityProfile::Guardian,"humanoid-17",{}},
    CharacterDefinition{CharacterId::Nova,"Nova",AbilityProfile::Precision,"humanoid-17",{}},
    CharacterDefinition{CharacterId::Volt,"Volt",AbilityProfile::Technology,"humanoid-17",{}},
    CharacterDefinition{CharacterId::Aura,"Aura",AbilityProfile::Support,"humanoid-17",{}},
};

inline constexpr std::array armor_styles{"Graphite","Slate","Sandstone"};
inline constexpr std::array visor_styles{"Cyan","Violet","Amber"};
inline constexpr std::array helmet_styles{"Survey","Field"};

struct CharacterStyle {
    unsigned armor=0, visor=0, helmet=0;
    bool operator==(const CharacterStyle &) const=default;
};

std::string serialize_character_style(CharacterStyle style);
std::optional<CharacterStyle> parse_character_style(std::string_view text);

} // namespace echo
