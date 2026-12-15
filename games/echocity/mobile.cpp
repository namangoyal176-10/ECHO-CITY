#include "mobile.h"

#include <algorithm>
#include <cmath>
#include <locale>
#include <sstream>

namespace echo {
namespace {
constexpr int joystick=-2,camera=-3;
}

bool ScreenRect::contains(float px,float py) const {
    return px>=x && py>=y && px<x+width && py<y+height;
}

TouchLayout touch_layout(ScreenRect safe,TouchScreen screen) {
    TouchLayout layout;
    layout.safe=safe;
    const float s=layout.scale=std::max(.25f,std::min(safe.width/760.f,safe.height/425.f));
    const float right=safe.x+safe.width,bottom=safe.y+safe.height;
    auto add=[&](TouchAction action,float x,float y,float w,float h) {
        layout.buttons[layout.count++]={action,{x,y,w*s,h*s}};
    };
    using A=TouchAction;
    if (screen==TouchScreen::Play) {
        layout.joystick={safe.x+23*s,bottom-174*s,151*s,151*s};
        layout.camera={safe.x+safe.width*.39f,safe.y+60*s,safe.width*.61f,safe.height-60*s};
        const float panel=right-18*s;
        add(A::Pause,panel-52*s,safe.y+15*s,52,43);
        add(A::Map,panel-112*s,safe.y+15*s,52,43);
        add(A::Inventory,panel-172*s,safe.y+15*s,52,43);
        add(A::View,panel-232*s,safe.y+15*s,52,43);
        add(A::Jump,panel-65*s,bottom-86*s,65,65);
        add(A::Crouch,panel-138*s,bottom-86*s,65,65);
        add(A::Interact,panel-65*s,bottom-159*s,65,65);
        add(A::Echo,panel-138*s,bottom-159*s,65,65);
        add(A::Sprint,safe.x+187*s,bottom-78*s,65,57);
    } else if (screen==TouchScreen::Pause) {
        const float left=safe.x+safe.width*.5f-178*s,top=safe.y+safe.height*.5f-115*s;
        add(A::Resume,left,top,172,50);
        add(A::Quit,left+184*s,top,172,50);
        add(A::Restart,left,top+60*s,172,50);
        add(A::Settings,left+184*s,top+60*s,172,50);
        add(A::Help,left,top+120*s,172,50);
#ifndef NDEBUG
        add(A::Diagnostics,left+184*s,top+120*s,172,50);
#endif
    } else if (screen==TouchScreen::Settings) {
        const float left=safe.x+safe.width*.5f-178*s,top=safe.y+safe.height*.5f-126*s;
        constexpr std::array keys{A::Quality,A::FrameRate,A::Distance,A::Brightness,A::Sensitivity,A::Opacity,
                                  A::Scale,A::EffectsQuality,A::Rain,A::Master,A::Music,A::Effects};
        add(A::Pause,right-110*s,safe.y+15*s,92,50);
        add(A::Mute,safe.x+18*s,safe.y+15*s,100,50);
        for (std::size_t i=0;i<keys.size();++i)
            add(keys[i],left+122*s*static_cast<float>(i%3),top+64*s*static_cast<float>(i/3),112,54);
    } else if (screen==TouchScreen::Help) {
        add(A::Pause,right-110*s,safe.y+15*s,92,50);
    } else {
        const auto close=screen==TouchScreen::Inventory ? A::Inventory:A::Map;
        add(close,right-100*s,safe.y+15*s,82,44);
        if (screen==TouchScreen::Inventory) {
            const float cx=safe.x+safe.width*.5f, cy=safe.y+safe.height*.5f;
            add(A::Health,cx-146*s,cy+30*s,140,51);
            add(A::Energy,cx+6*s,cy+30*s,140,51);
        }
    }
    return layout;
}

TouchFrame TouchMapper::input(std::span<const TouchPoint> points,const TouchLayout &layout) {
    TouchFrame frame;
    if (wait_release_) {
        if (points.empty()) wait_release_=false;
        return frame;
    }
    for (auto &contact:tracked_) {
        if (std::ranges::find(points,contact.id,&TouchPoint::id)==points.end()) contact={};
    }
    for (const auto point:points) {
        if (point.id<0) continue;
        auto contact=std::ranges::find(tracked_,point.id,&Contact::id);
        if (contact==tracked_.end()) {
            contact=std::ranges::find(tracked_,-1,&Contact::id);
            if (contact==tracked_.end()) break;
            int role=-1;
            for (const auto &button:layout.controls()) {
                if (button.rect.contains(point.x,point.y)) {
                    role=static_cast<int>(button.action);
                    frame.pressed|=1u<<role;
                    break;
                }
            }
            if (role<0 && layout.joystick.contains(point.x,point.y) &&
                std::ranges::find(tracked_,joystick,&Contact::role)==tracked_.end()) role=joystick;
            if (role==-1 && layout.camera.contains(point.x,point.y) &&
                std::ranges::find(tracked_,camera,&Contact::role)==tracked_.end()) role=camera;
            *contact={point.id,role,point.x,point.y};
        }
        if (contact->role==joystick) {
            const float range=layout.joystick.width*.30f;
            const float dx=(point.x-contact->x)/range,dy=(contact->y-point.y)/range;
            const float magnitude=std::hypot(dx,dy);
            if (magnitude>.12f) {
                const float strength=std::min(1.f,(magnitude-.12f)/.88f)/magnitude;
                frame.right=dx*strength;
                frame.forward=dy*strength;
            }
        } else if (contact->role==camera) {
            frame.look_x=std::clamp((point.x-contact->x)/layout.scale,-70.f,70.f);
            frame.look_y=std::clamp((point.y-contact->y)/layout.scale,-70.f,70.f);
            contact->x=point.x;
            contact->y=point.y;
        } else if (contact->role>=0) {
            frame.held|=1u<<contact->role;
        }
    }
    return frame;
}

TouchFrame TouchMapper::input_packets(std::span<const TouchPacket> packets,const TouchLayout &layout) {
    TouchFrame result;
    for (const auto &packet:packets) {
        if (packet.cancelled) {
            tracked_.fill({});
            wait_release_=false;
            result={};
            continue;
        }
        const auto next=input(packet.active(),layout);
        result.right=next.right;
        result.forward=next.forward;
        result.held=next.held;
        result.pressed|=next.pressed;
        result.look_x+=next.look_x;
        result.look_y+=next.look_y;
    }
    return result;
}

void TouchMapper::reset() {
    tracked_.fill({});
    wait_release_=true;
}

float MobileSettings::fog_distance() const {
    if (distance==1) return 56;
    if (distance==2) return 100;
    return quality==Quality::Low ? 64.f:quality==Quality::Medium ? 83.f:118.f;
}

float MobileSettings::camera_scale() const {
    return std::array{.0032f,.0048f,.007f}[static_cast<std::size_t>(sensitivity)];
}

float MobileSettings::render_scale() const {
    return std::array{.65f,.82f,1.f}[static_cast<std::size_t>(scale)];
}

float MobileSettings::button_opacity() const {
    return std::array{.44f,.69f,.92f}[static_cast<std::size_t>(opacity)];
}

std::string serialize_mobile_settings(const MobileSettings &settings) {
    std::ostringstream out;
    out.imbue(std::locale::classic());
    out<<"ECHO_MOBILE_2 "<<static_cast<int>(settings.quality)<<' '<<settings.fps<<' '<<settings.distance<<' '
       <<settings.audio.master<<' '<<settings.audio.music<<' '<<settings.audio.effects<<' '<<settings.audio.muted<<' '<<settings.rain<<' '<<settings.brightness<<' '<<settings.sensitivity<<' '<<settings.opacity
       <<' '<<settings.scale<<' '<<settings.effects<<'\n';
    return out.str();
}

std::optional<MobileSettings> parse_mobile_settings(std::string_view text) {
    std::istringstream in{std::string(text)};
    in.imbue(std::locale::classic());
    std::string version,extra;
    int quality=0,muted=0,rain=0;
    MobileSettings settings;
    if (!(in>>version>>quality>>settings.fps>>settings.distance>>settings.audio.master
          >>settings.audio.music>>settings.audio.effects>>muted>>rain) || (version!="ECHO_MOBILE_1" && version!="ECHO_MOBILE_2") ||
        quality<0 || quality>2 || (settings.fps!=30 && settings.fps!=60) ||
        settings.distance<0 || settings.distance>2 || muted<0 || muted>1 || rain<0 || rain>1) return {};
    if (version=="ECHO_MOBILE_2" && !(in>>settings.brightness>>settings.sensitivity>>settings.opacity
                                    >>settings.scale>>settings.effects)) return {};
    if (in>>extra) return {};
    for (const int option:{settings.brightness,settings.sensitivity,settings.opacity,settings.scale,settings.effects})
        if (option<0 || option>2) return {};
    for (const float volume:{settings.audio.master,settings.audio.music,settings.audio.effects})
        if (!std::isfinite(volume) || volume<0 || volume>1) return {};
    settings.quality=static_cast<Quality>(quality);
    settings.audio.muted=muted!=0;
    settings.rain=rain!=0;
    return settings;
}

bool MobileLifecycle::update(bool foreground,bool focused,bool surface,bool audio_focus) {
    const bool previous=playable;
    playable=foreground && focused && surface;
    audio=playable && audio_focus;
    return previous && !playable;
}
} // namespace echo
