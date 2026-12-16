#include "echo_display.h"

#include <algorithm>
#include <cmath>
#include <numbers>

#include <raylib.h>
#include <rlgl.h>

namespace echo {
namespace {
constexpr Color cyan{83,231,240,255}, gold{252,197,97,255}, purple{212,151,255,255};
constexpr Color red{255,93,112,255}, grey{189,218,229,255}, panel{10,22,37,224};
Vector3 native(Vec3 p) { return {p.x,p.y,p.z}; }
Camera3D camera(const lam::three::PerspectiveView &view) {
    return {native(view.eye),native(view.target),{0,1,0},view.vertical_fov,CAMERA_PERSPECTIVE};
}

struct Symbol {Color color; const char *text;};
Symbol symbol(ScanKind kind) {
    switch (kind) {
        case ScanKind::Enemy: return {red,"!"};
        case ScanKind::Resource: return {gold,"+"};
        case ScanKind::Objective: return {purple,"*"};
        case ScanKind::Terminal: return {cyan,"T"};
        case ScanKind::Door: return {grey,"D"};
        case ScanKind::Checkpoint: return {cyan,"C"};
        case ScanKind::Secret: return {purple,"?"};
        default: return {cyan,"."};
    }
}

void line(Vec3 a,Vec3 b,Color color) {
    rlColor4ub(color.r,color.g,color.b,color.a);
    rlVertex3f(a.x,a.y,a.z);
    rlVertex3f(b.x,b.y,b.z);
}

void ring(Vec3 center,float radius,int segments,Color color) {
    Vec3 previous=center+Vec3{radius,0,0};
    for (int i=1;i<=segments;++i) {
        const float angle=static_cast<float>(i)*2.f*std::numbers::pi_v<float>/static_cast<float>(segments);
        const Vec3 next=center+Vec3{radius*std::cos(angle),0,radius*std::sin(angle)};
        line(previous,next,color);
        previous=next;
    }
}

void clipped_edge(Vec3 a,Vec3 b,Vec3 origin,float radius,Color color) {
    const auto d=b-a, m=a-origin;
    const float dd=dot(d,d), md=dot(m,d);
    const float disc=md*md-dd*(dot(m,m)-radius*radius);
    if (dd==0 || disc<=0) return;
    const float root=std::sqrt(disc);
    const float lo=std::max(0.f,(-md-root)/dd),hi=std::min(1.f,(-md+root)/dd);
    if (lo<hi) line(a+d*lo,a+d*hi,color);
}
} // namespace

bool EchoDistortion::begin(const EchoVision &vision,Quality quality,float resolution_scale,bool showcase) {
    const bool wants_distortion=quality==Quality::High && vision.active() && vision.age()<EchoVision::sweep_seconds &&
                                (rlGetVersion()==RL_OPENGL_33 || rlGetVersion()==RL_OPENGL_ES_30);
    const bool wants_grade=showcase && quality==Quality::High &&
                           (rlGetVersion()==RL_OPENGL_33 || rlGetVersion()==RL_OPENGL_ES_30);
    if ((wants_distortion || wants_grade) && !tried_) {
        tried_=true;
        constexpr auto fragment=R"(#version 330
            in vec2 fragTexCoord;
            in vec4 fragColor;
            uniform sampler2D texture0;
            uniform vec3 echoSweep;
            uniform vec3 showcaseGrade;
            vec3 highlights(vec2 uv) {
                vec3 rgb=texture(texture0,clamp(uv,0.0,1.0)).rgb;
                return max(rgb-vec3(0.64),vec3(0.0));
            }
            out vec4 finalColor;
            void main() {
                vec2 uv=fragTexCoord;
                float band=1.0-smoothstep(0.0,0.13,abs(uv.y-echoSweep.x));
                uv.x+=sin(uv.y*57.0+echoSweep.x*16.0)*band*echoSweep.y*echoSweep.z;
                vec4 source=texture(texture0,clamp(uv,0.0,1.0));
                if (showcaseGrade.z>0.0) {
                    vec2 dx=vec2(showcaseGrade.x,0.0),dy=vec2(0.0,showcaseGrade.y);
                    vec3 glow=(highlights(uv+dx)+highlights(uv-dx)+highlights(uv+dy)+highlights(uv-dy))*0.17;
                    vec3 light=(source.rgb+glow)*vec3(1.045,1.040,1.067);
                    source.rgb=light*(1.18/(1.0+0.18*light));
                }
                finalColor=source*fragColor;
            })";
        if (rlGetVersion()==RL_OPENGL_ES_30) {
            const std::string_view source=fragment;
            const auto es=std::string("#version 300 es\nprecision mediump float;\n")+
                          std::string(source.substr(source.find('\n')+1));
            shader_=LoadShaderFromMemory(nullptr,es.c_str());
        } else shader_=LoadShaderFromMemory(nullptr,fragment);
        if (shader_.id && shader_.id!=rlGetShaderIdDefault()) {
            sweep_=GetShaderLocation(shader_,"echoSweep");
            grade_=GetShaderLocation(shader_,"showcaseGrade");
        }
    }
    distort_=wants_distortion && sweep_>=0;
    composite_=wants_grade && grade_>=0;
    if (!distort_ && !composite_ && resolution_scale>=.999f) return false;
    const int width=static_cast<int>(static_cast<float>(GetScreenWidth())*resolution_scale);
    const int height=static_cast<int>(static_cast<float>(GetScreenHeight())*resolution_scale);
    if (width<1 || height<1) return false;
    if (target_width_!=width || target_height_!=height) {
        target_width_=width;
        target_height_=height;
        if (IsRenderTextureValid(target_)) UnloadRenderTexture(target_);
        target_=LoadRenderTexture(width,height);
        if (IsRenderTextureValid(target_)) SetTextureFilter(target_.texture,TEXTURE_FILTER_BILINEAR);
    }
    if (!IsRenderTextureValid(target_)) return false;
    BeginTextureMode(target_);
    return true;
}

void EchoDistortion::end(const EchoVision &vision) {
    EndTextureMode();
    const float width=static_cast<float>(target_.texture.width),height=static_cast<float>(target_.texture.height);
    const float phase=std::clamp(vision.age()/EchoVision::sweep_seconds,0.f,1.f);
    const float params[]{phase,1.5f/width,distort_ ? vision.opacity()*std::sin(phase*std::numbers::pi_v<float>):0.f};
    if (distort_ || composite_) {
        BeginShaderMode(shader_);
        SetShaderValue(shader_,sweep_,params,SHADER_UNIFORM_VEC3);
        const float grade[]{2.6f/width,2.6f/height,composite_ ? 1.f:0.f};
        SetShaderValue(shader_,grade_,grade,SHADER_UNIFORM_VEC3);
    }
    DrawTexturePro(target_.texture,{0,0,width,-height},
                   {0,0,static_cast<float>(GetScreenWidth()),static_cast<float>(GetScreenHeight())},{},0,WHITE);
    if (distort_ || composite_) EndShaderMode();
}

void EchoDistortion::release() {
    if (IsRenderTextureValid(target_)) UnloadRenderTexture(target_);
    if (shader_.id && shader_.id!=rlGetShaderIdDefault()) UnloadShader(shader_);
    target_={};
    shader_={};
    sweep_=grade_=-1;
    tried_=false;
    target_width_=target_height_=0;
}

void draw_attack_telegraphs(const SecurityCrew &crew,const lam::three::PerspectiveView &view) {
    const auto has_attack=[](const Robot &robot) {
        return robot.was_near && (robot.behavior==Behavior::Attack || robot.impact>0);
    };
    if (std::ranges::none_of(crew.roster(),has_attack)) return;
    BeginMode3D(camera(view));
    rlCheckRenderBatchLimit(480);
    rlBegin(RL_LINES);
    for (const auto &robot:crew.roster()) {
        if (!has_attack(robot)) continue;
        const bool hunter=robot.kind==RobotKind::Hunter;
        if (robot.behavior==Behavior::Attack) {
            const auto config=profile(robot.kind);
            const float windup=std::clamp(1.f-robot.timer/config.windup,0.f,1.f);
            const auto point=robot.attack_target+Vec3{0,.065f,0};
            ring(point,hunter ? .92f:.49f,20,Fade(gold,.69f+.3f*windup));
            if (hunter) {
                ring(point,.91f*(1.f-windup)+.02f,16,Fade(red,.9f));
                line(robot.position+Vec3{0,1.20f,-.15f},point+Vec3{0,.21f,0},Fade(red,.56f));
            }
        } else if (hunter) {
            ring(robot.attack_target+Vec3{0,.08f,0},1.28f-robot.impact,20,Fade(red,robot.impact/.28f));
        }
    }
    rlEnd();
    EndMode3D();
}

void draw_echo_world(const EchoVision &vision,const lam::three::PerspectiveView &view,
                     std::span<const Bounds> edges,Quality quality) {
    if (!vision.active()) return;
    const auto origin=vision.origin();
    const float opacity=vision.opacity(), radius=vision.wave();
    const float sweep=std::clamp(1.f-vision.age()/(EchoVision::sweep_seconds+.35f),0.f,1.f);
    BeginMode3D(camera(view));
    rlCheckRenderBatchLimit(768);
    rlBegin(RL_LINES);
    if (sweep>0) {
        const int segments=quality==Quality::Low ? 32:64;
        ring(origin-Vec3{0,.86f,0},radius,segments,Fade(cyan,.78f*sweep*opacity));
        ring(origin-Vec3{0,.83f,0},radius*.83f,segments,Fade(cyan,.42f*sweep*opacity));
        ring(origin-Vec3{0,.70f,0},radius*.95f,segments/2,Fade(purple,.54f*sweep*opacity));
        if (quality!=Quality::Low) {
            for (int i=0;i<20;++i) {
                const float angle=static_cast<float>(i)*2.f*std::numbers::pi_v<float>/20.f;
                const auto p=origin+Vec3{radius*std::cos(angle),-.85f+.52f*std::sin(angle*5.f+radius),radius*std::sin(angle)};
                line(p,p+Vec3{0,.24f,0},Fade(cyan,sweep*opacity));
            }
        }
    }
    const auto wire=Fade(cyan,.47f*opacity);
    for (const auto b:edges) {
        for (int mask=0;mask<8;++mask) {
            const Vec3 a{mask&1 ? b.max.x:b.min.x,mask&2 ? b.max.y:b.min.y,mask&4 ? b.max.z:b.min.z};
            if (!(mask&1)) clipped_edge(a,{b.max.x,a.y,a.z},origin,radius,wire);
            if (!(mask&2)) clipped_edge(a,{a.x,b.max.y,a.z},origin,radius,wire);
            if (!(mask&4)) clipped_edge(a,{a.x,a.y,b.max.z},origin,radius,wire);
        }
    }
    rlEnd();
    EndMode3D();
}

unsigned draw_echo_markers(const EchoVision &vision,const SecurityCrew &crew,const Expedition &expedition,
                           const lam::three::PerspectiveView &view,int top,int bottom) {
    if (!vision.active()) return 0;
    const int width=GetScreenWidth(),height=GetScreenHeight();
    const auto cam=camera(view);
    const auto forward=lam::three::normalized(view.target-view.eye);
    unsigned enemies=0;
    for (const auto &hit:vision.hits()) {
        if (!vision.reached(hit) || (hit.token<64 && expedition.taken(hit.token))) continue;
        auto point=hit.point;
        float awareness=0,core=0;
        Vec3 core_point{};
        if (hit.kind==ScanKind::Enemy) {
            const auto &robot=crew.roster()[hit.id];
            if (robot.outlined<=0) continue;
            ++enemies;
            awareness=std::clamp(robot.awareness,0.f,1.f);
            const float marker_height=robot.kind==RobotKind::Watcher ? .55f:robot.kind==RobotKind::Stalker ? 1.35f:
                               robot.kind==RobotKind::Hunter ? 2.10f:1.86f;
            point=robot.position+Vec3{0,marker_height,0};
            core=hunter_core_exposure(robot);
            if (core>0) core_point=robot.position+lam::three::rotate({0,1.55f,.45f},{0,robot.yaw,0});
        }
        if (dot(point-view.eye,forward)<.45f) continue;
        const auto screen=GetWorldToScreen(native(point),cam);
        if (screen.x<16 || screen.x>static_cast<float>(width-16) || screen.y<static_cast<float>(top) || screen.y>static_cast<float>(bottom)) continue;
        const auto [tint,glyph]=symbol(hit.kind);
        const auto color=Fade(tint,vision.opacity());
        DrawPolyLines(screen,4,9,0,color);
        DrawText(glyph,static_cast<int>(screen.x)-3,static_cast<int>(screen.y)-5,10,color);
        if (hit.kind==ScanKind::Enemy) {
            const int x=static_cast<int>(screen.x)-12,y=static_cast<int>(screen.y)+13;
            DrawRectangle(x,y,24,2,Fade(grey,.32f*vision.opacity()));
            DrawRectangle(x,y,static_cast<int>(24*awareness),2,color);
        }
        if (core>0 && dot(core_point-view.eye,forward)>.45f) {
            const auto weak_spot=GetWorldToScreen(native(core_point),cam);
            DrawPolyLines(weak_spot,4,6,45,Fade(cyan,core*vision.opacity()));
            if (core>.5f && std::abs(screen.x-static_cast<float>(width)*.5f)<115.f)
                DrawText("CORE EXPOSED",static_cast<int>(weak_spot.x)+9,static_cast<int>(weak_spot.y),10,cyan);
        }
        const float dx=screen.x-static_cast<float>(width)*.5f,dy=screen.y-static_cast<float>(height)*.5f;
        if (dx*dx+dy*dy<110.f*110.f && !hit.label.empty())
            DrawText(hit.label.data(),static_cast<int>(screen.x)+13,static_cast<int>(screen.y)-5,11,color);
    }
    return enemies;
}

void draw_echo_hud(const EchoVision &vision,const SecurityCrew &crew,const Expedition &expedition,
                   const lam::three::PerspectiveView &view,const OperatorState &player,float energy_cost,std::string_view notice) {
    const int width=GetScreenWidth(),height=GetScreenHeight(),x=17,y=height-172;
    DrawRectangle(x,y,228,52,panel);
    DrawRectangleLines(x,y,228,52,Fade(cyan,.62f));
    DrawCircleLines(x+23,y+21,13,cyan);
    DrawText("Q",x+18,y+15,13,cyan);
    const char *status=vision.active() ? "SCANNING" : vision.cooldown()>0 ? TextFormat("RECHARGE %.1fs",vision.cooldown()):
                       player.energy<energy_cost ? "LOW ENERGY":"READY";
    DrawText(TextFormat("ECHO VISION / %s",status),x+44,y+8,13,cyan);
    DrawRectangle(x+44,y+28,159,4,Fade(grey,.23f));
    DrawRectangle(x+44,y+28,static_cast<int>(159*std::clamp(player.energy/100.f,0.f,1.f)),4,cyan);
    DrawText(TextFormat("ENERGY %.0f%%",player.energy),x+44,y+36,10,grey);
    if (!notice.empty()) DrawText(notice.data(),x,y-16,12,gold);
    if (!vision.active()) return;

    const unsigned enemies=draw_echo_markers(vision,crew,expedition,view,140,height-70);
    DrawText(TextFormat("%u HOSTILES LOCATED",enemies),x+111,y+36,10,red);
    const int margin=14,bracket=45;
    const auto frame=Fade(cyan,.33f*vision.opacity());
    for (int side:{-1,1}) {
        const int px=side<0 ? margin:width-margin;
        DrawLine(px,margin,px+bracket*(-side),margin,frame);
        DrawLine(px,margin,px,margin+bracket,frame);
    }
}
} // namespace echo
