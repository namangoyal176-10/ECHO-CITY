#pragma once

#include "gameplay.h"
#include "audio_model.h"
#include "city.h"
#include "character_style.h"
#include "security.h"

#include <lam/three/renderer.h>
#include <raylib.h>

namespace echo {

enum class MenuItem { Resume, Recover, Quit };
struct PauseLayout {
    Rectangle panel;
    Rectangle resume;
    Rectangle recover;
    Rectangle quit;
};

PauseLayout pause_layout(int width, int height);
void draw_interface(const OperatorState &state, const lam::three::CharacterBody &body,
                    lam::three::ViewMode camera, lam::three::RenderStats stats, unsigned long long ticks,
                    bool debug,bool paused,Quality quality,const AudioSettings &audio,AudioBus bus,
                    float sensitivity,MenuItem selected);
void draw_exploration(const City &city,const Exploration &exploration,const Expedition &expedition,
                      Vec3 feet,float yaw,bool expanded,bool paused);
void draw_wardrobe(CharacterStyle look);
void draw_journal(const City &city,const Expedition &expedition,const Exploration &exploration);
void draw_mission(const City &city,const Expedition &expedition,const Exploration &exploration,Vec3 feet,
                  const Action *action,std::string_view notice,
                  bool inventory,bool paused);
void draw_security(Detection alert,float flash,bool debug,std::size_t active);
void draw_weather(double time,Quality quality,Weather weather);

} // namespace echo
