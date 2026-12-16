#include "character_style.h"

#include <sstream>

namespace echo {

std::string serialize_character_style(CharacterStyle style) {
    return "ECHO_RAVEN_1 "+std::to_string(style.armor)+" "+std::to_string(style.visor)+" "+
           std::to_string(style.helmet)+"\n";
}

std::optional<CharacterStyle> parse_character_style(std::string_view text) {
    std::istringstream input{std::string(text)};
    std::string version,extra;
    CharacterStyle style;
    if (!(input>>version>>style.armor>>style.visor>>style.helmet) || version!="ECHO_RAVEN_1" ||
        style.armor>=armor_styles.size() || style.visor>=visor_styles.size() || style.helmet>=helmet_styles.size() ||
        (input>>extra)) return {};
    return style;
}

} // namespace echo
