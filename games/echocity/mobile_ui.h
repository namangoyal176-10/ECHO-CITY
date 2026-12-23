#pragma once

#include "city.h"
#include "character_style.h"
#include "echo_vision.h"
#include "mobile.h"
#include "security.h"

namespace echo {

void draw_wardrobe_touch(const TouchLayout &layout,const TouchFrame &input,CharacterStyle style,const MobileSettings &settings);

void draw_mobile(const TouchLayout &layout,TouchScreen screen,const TouchFrame &input,const MobileSettings &settings,
                 const City &city,const Exploration &exploration,const Expedition &expedition,const OperatorState &player,
                 const EchoVision &vision,Detection detection,Vec3 feet,float yaw,std::string_view ability_status,std::string_view notice,
                 const Action *action,unsigned hostiles,bool first_person,const MobileTutorial &tutorial);

} // namespace echo
