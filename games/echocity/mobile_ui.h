#pragma once

#include "city.h"
#include "echo_vision.h"
#include "mobile.h"
#include "security.h"

namespace echo {

void draw_mobile(const TouchLayout &layout,TouchScreen screen,const TouchFrame &input,const MobileSettings &settings,
                 const City &city,const Exploration &exploration,const Expedition &expedition,const OperatorState &player,
                 const EchoVision &vision,Detection detection,Vec3 feet,float yaw,std::string_view notice,
                 const Action *action,unsigned hostiles,bool first_person,const MobileTutorial &tutorial);

} // namespace echo
