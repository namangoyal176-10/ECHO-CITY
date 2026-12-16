#pragma once

#include "mobile.h"

namespace echo::android {
void install_logging();
void log_device();
std::string storage();
bool foreground();
bool practice_requested();
bool training_requested();
bool audio_focus();
bool consume_back();
std::span<const TouchPacket> drain_touch();
ScreenRect safe_area(float width,float height);
}
