#pragma once

#include "crew.h"
#include "echo_vision.h"

#include <raylib.h>

namespace echo {

class EchoDistortion {
public:
    bool begin(const EchoVision &vision,Quality quality,float resolution_scale=1.f,bool showcase=false);
    void end(const EchoVision &vision);
    void release();
private:
    RenderTexture2D target_{};
    Shader shader_{};
    int sweep_=-1,grade_=-1;
    bool tried_=false,distort_=false,composite_=false;
    int target_width_=0,target_height_=0;
};

void draw_attack_telegraphs(const SecurityCrew &crew,const lam::three::PerspectiveView &view);
void draw_echo_world(const EchoVision &vision,const lam::three::PerspectiveView &view,
                     std::span<const Bounds> edges,Quality quality);
unsigned draw_echo_markers(const EchoVision &vision,const SecurityCrew &crew,const Expedition &expedition,
                           const lam::three::PerspectiveView &view,int top,int bottom);
void draw_echo_hud(const EchoVision &vision,const SecurityCrew &crew,const Expedition &expedition,
                   const lam::three::PerspectiveView &view,const OperatorState &player,float energy_cost,std::string_view ability);

} // namespace echo
