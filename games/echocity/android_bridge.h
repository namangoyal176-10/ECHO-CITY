#pragma once

#include "mobile.h"

namespace echo::android {
void install_logging();
std::string storage();
bool foreground();
bool audio_focus();
bool consume_back();
ScreenRect safe_area(float width,float height);
}
