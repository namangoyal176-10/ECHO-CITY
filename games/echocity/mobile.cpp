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

TouchLayout touch_layout(ScreenRect safe,TouchScreen screen,bool combat) {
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
        add(A::Ability,safe.x+260*s,bottom-78*s,65,57);
        if (combat) {
            add(A::Fire,panel-65*s,bottom-234*s,65,65);
            add(A::Aim,panel-138*s,bottom-234*s,65,65);
            add(A::Reload,panel-215*s,bottom-145*s,66,48);
            add(A::CycleWeapon,panel-215*s,bottom-85*s,66,48);
        }
    } else if (screen==TouchScreen::Armory) {
        const float cx=safe.x+safe.width*.5f,cy=safe.y+safe.height*.5f;
        add(A::Pause,right-109*s,safe.y+15*s,92,44);
        for (unsigned i=0;i<3;++i)
            add(operation_buttons[i],cx+(-245.f+static_cast<float>(i)*165.f)*s,cy+58*s,154,41);
        constexpr std::array upgrades{A::OptionFour,A::OptionFive,A::OptionSix,A::Reload,A::CycleWeapon};
        for (unsigned i=0;i<upgrades.size();++i)
            add(upgrades[i],cx+(-300.f+static_cast<float>(i)*121.f)*s,cy+115*s,114,41);
    } else if (screen==TouchScreen::Abilities || screen==TouchScreen::Circuit) {
        add(A::Pause,right-109*s,safe.y+15*s,92,47);
        const bool circuit=screen==TouchScreen::Circuit;
        const unsigned cols=circuit ? 4u:2u, count=circuit ? 4u:6u;
        const float width=circuit ? 91.f:192.f;
        const float cx=safe.x+safe.width*.5f,cy=safe.y+safe.height*.5f;
        for (unsigned i=0;i<count;++i)
            add(operation_buttons[i],cx+(static_cast<float>(i%cols)-static_cast<float>(cols)*.5f)*(width+8)*s,
                cy+(-18.f+53.f*static_cast<float>(i/cols))*s,width,44);
    } else if (screen==TouchScreen::Pause) {
        const float left=safe.x+safe.width*.5f-178*s,top=safe.y+safe.height*.5f-115*s;
        add(A::Resume,left,top,172,50);
        add(A::Quit,left+184*s,top,172,50);
        add(A::Restart,left,top+60*s,172,50);
        add(A::Settings,left+184*s,top+60*s,172,50);
        add(A::Help,left,top+120*s,172,50);
        add(A::Journal,left,top+180*s,172,50);
        add(A::Wardrobe,left+184*s,top+180*s,172,50);
#ifndef NDEBUG
        add(A::Diagnostics,left+184*s,top+120*s,172,50);
#endif
    } else if (screen==TouchScreen::Settings) {
        const float left=safe.x+safe.width*.5f-178*s,top=safe.y+safe.height*.5f-126*s;
        constexpr std::array keys{A::Quality,A::FrameRate,A::Distance,A::Brightness,A::Sensitivity,A::Opacity,
                                  A::Scale,A::EffectsQuality,A::Rain,A::Master,A::Music,A::Effects};
        add(A::Pause,right-110*s,safe.y+15*s,92,50);
        add(A::Mute,safe.x+18*s,safe.y+15*s,100,50);
        add(A::AudioTest,safe.x+safe.width*.5f-133*s,safe.y+15*s,126,50);
        add(A::CameraOptions,safe.x+safe.width*.5f+7*s,safe.y+15*s,126,50);
        for (std::size_t i=0;i<keys.size();++i)
            add(keys[i],left+122*s*static_cast<float>(i%3),top+64*s*static_cast<float>(i/3),112,54);
    } else if (screen==TouchScreen::Wardrobe) {
        const float x=right-309*s,y=safe.y+safe.height*.5f-98*s;
        add(A::Pause,right-109*s,safe.y+15*s,92,47);
        add(A::ArmorStyle,x,y,276,43);
        add(A::VisorStyle,x,y+51*s,276,43);
        add(A::HelmetStyle,x,y+102*s,276,43);
        add(A::TurnLeft,x,y+161*s,133,46);
        add(A::TurnRight,x+143*s,y+161*s,133,46);
    } else if (screen==TouchScreen::Journal) {
        add(A::Pause,right-110*s,safe.y+15*s,92,50);
        const float cx=safe.x+safe.width*.5f,cy=safe.y+safe.height*.5f;
        for (std::size_t i=0;i<journal_buttons.size();++i)
            add(journal_buttons[i],cx-270*s,cy-113*s+static_cast<float>(i)*38*s,184,32);
    } else if (screen==TouchScreen::Camera) {
        const float left=safe.x+safe.width*.5f-178*s,top=safe.y+safe.height*.5f-62*s;
        constexpr std::array controls{A::Sensitivity,A::Vertical,A::Invert,A::Smooth,A::Boom,A::DeadZone};
        add(A::Pause,right-110*s,safe.y+15*s,92,50);
        for (std::size_t i=0;i<controls.size();++i)
            add(controls[i],left+122*s*static_cast<float>(i%3),top+64*s*static_cast<float>(i/3),112,54);
    } else if (screen==TouchScreen::Help) {
        add(A::Pause,right-110*s,safe.y+15*s,92,50);
        add(A::Tutorial,safe.x+safe.width*.5f-90*s,bottom-69*s,180,48);
    } else {
        const auto close=screen==TouchScreen::Inventory ? A::Inventory:A::Map;
        add(close,right-100*s,safe.y+15*s,82,44);
        if (screen==TouchScreen::Inventory) {
            const float cx=safe.x+safe.width*.5f, cy=safe.y+safe.height*.5f;
            add(A::Health,cx-146*s,cy+30*s,140,51);
            add(A::Energy,cx+6*s,cy+30*s,140,51);
            add(A::Ability,cx-146*s,cy+88*s,140,43);
            add(A::Armory,cx+6*s,cy+88*s,140,43);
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
                    frame.pressed|=action_bit(button.action);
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
            if (magnitude>dead_zone_) {
                const float strength=std::min(1.f,(magnitude-dead_zone_)/(1.f-dead_zone_))/magnitude;
                frame.right=dx*strength;
                frame.forward=dy*strength;
            }
        } else if (contact->role==camera) {
            frame.look_x=std::clamp((point.x-contact->x)/layout.scale,-70.f,70.f);
            frame.look_y=std::clamp((point.y-contact->y)/layout.scale,-70.f,70.f);
            contact->x=point.x;
            contact->y=point.y;
        } else if (contact->role>=0) {
            frame.held|=action_bit(static_cast<TouchAction>(contact->role));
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
            result={.cancelled=true};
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
    result.look_x=std::clamp(result.look_x,-108.f,108.f);
    result.look_y=std::clamp(result.look_y,-108.f,108.f);
    return result;
}

void TouchMapper::transition() {
    // Old contacts remain ignored until they lift. Fresh fingers are accepted immediately.
    for (auto &contact:tracked_) contact.role=-1;
}

void TouchMapper::set_dead_zone(float fraction) { dead_zone_=std::clamp(fraction,0.f,.5f); }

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

float MobileSettings::pitch_scale() const { return std::array{.0022f,.0034f,.0050f}[static_cast<std::size_t>(vertical)]*(invert ? -1.f:1.f); }
float MobileSettings::camera_rate() const { return std::array{20.f,40.f,90.f}[static_cast<std::size_t>(smoothing)]; }
float MobileSettings::camera_boom() const { return std::array{3.3f,4.25f,5.2f}[static_cast<std::size_t>(boom)]; }
float MobileSettings::stick_dead_zone() const { return std::array{.07f,.12f,.18f}[static_cast<std::size_t>(dead_zone)]; }

float MobileSettings::render_scale() const {
    return std::array{.65f,.82f,1.f}[static_cast<std::size_t>(scale)];
}

float MobileSettings::button_opacity() const {
    return std::array{.44f,.69f,.92f}[static_cast<std::size_t>(opacity)];
}

std::string serialize_mobile_settings(const MobileSettings &settings) {
    std::ostringstream out;
    out.imbue(std::locale::classic());
    out<<"ECHO_MOBILE_4 "<<static_cast<int>(settings.quality)<<' '<<settings.fps<<' '<<settings.distance<<' '
       <<settings.audio.master<<' '<<settings.audio.music<<' '<<settings.audio.effects<<' '<<settings.audio.muted<<' '<<static_cast<unsigned>(settings.weather)<<' '<<settings.brightness<<' '<<settings.sensitivity<<' '<<settings.opacity
       <<' '<<settings.scale<<' '<<settings.effects<<' '<<settings.vertical<<' '<<settings.smoothing
       <<' '<<settings.boom<<' '<<settings.dead_zone<<' '<<settings.invert<<'\n';
    return out.str();
}

std::optional<MobileSettings> parse_mobile_settings(std::string_view text) {
    std::istringstream in{std::string(text)};
    in.imbue(std::locale::classic());
    std::string version,extra;
    int quality=0,muted=0,rain=0,invert=0;
    MobileSettings settings;
    if (!(in>>version>>quality>>settings.fps>>settings.distance>>settings.audio.master
          >>settings.audio.music>>settings.audio.effects>>muted>>rain) || (version!="ECHO_MOBILE_1" && version!="ECHO_MOBILE_2" && version!="ECHO_MOBILE_3" && version!="ECHO_MOBILE_4") ||
        quality<0 || quality>2 || (settings.fps!=30 && settings.fps!=60) ||
        settings.distance<0 || settings.distance>2 || muted<0 || muted>1 || rain<0 || rain>(version=="ECHO_MOBILE_4" ? 3:1)) return {};
    if (version!="ECHO_MOBILE_1" && !(in>>settings.brightness>>settings.sensitivity>>settings.opacity
                                    >>settings.scale>>settings.effects)) return {};
    settings.vertical=settings.sensitivity;
    if ((version=="ECHO_MOBILE_3" || version=="ECHO_MOBILE_4") && (!(in>>settings.vertical>>settings.smoothing>>settings.boom>>settings.dead_zone>>invert)
                                     || invert<0 || invert>1)) return {};
    settings.invert=invert!=0;
    if (in>>extra) return {};
    for (const int option:{settings.brightness,settings.sensitivity,settings.opacity,settings.scale,settings.effects,settings.vertical,settings.smoothing,settings.boom,settings.dead_zone})
        if (option<0 || option>2) return {};
    for (const float volume:{settings.audio.master,settings.audio.music,settings.audio.effects})
        if (!std::isfinite(volume) || volume<0 || volume>1) return {};
    settings.quality=static_cast<Quality>(quality);
    settings.audio.muted=muted!=0;
    settings.weather=static_cast<Weather>(rain);
    return settings;
}

void MobileTutorial::observe(TutorialStep event) {
    if (active && next==event && next!=TutorialStep::Complete)
        next=static_cast<TutorialStep>(static_cast<unsigned>(next)+1u);
}

std::string_view MobileTutorial::prompt() const {
    constexpr std::array<std::string_view,12> text{
        "TRAINING 1/11  Push the left joystick to move",
        "TRAINING 2/11  Swipe the right side to look",
        "TRAINING 3/11  Move and swipe at the same time",
        "TRAINING 4/11  Tap JUMP",
        "TRAINING 5/11  Hold RUN while moving",
        "TRAINING 6/11  Hold CROUCH",
        "TRAINING 7/11  Face a door and tap USE",
        "TRAINING 8/11  Tap USE near a collectible",
        "TRAINING 9/11  Tap ECHO",
        "TRAINING 10/11  Crouch near a robot without being detected",
        "TRAINING 11/11  Follow a mission marker and finish an objective",
        "TRAINING COMPLETE  Replay or dismiss from Controls"};
    return active ? text[static_cast<std::size_t>(next)]:std::string_view{};
}

bool MobileLifecycle::update(bool foreground,bool focused,bool surface,bool audio_focus) {
    const bool previous=playable;
    playable=foreground && focused && surface;
    audio=playable && audio_focus;
    return previous && !playable;
}
} // namespace echo
