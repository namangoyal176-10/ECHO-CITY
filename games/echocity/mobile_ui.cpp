#include "mobile_ui.h"

#include <algorithm>
#include <cmath>

#include <raylib.h>

namespace echo {
namespace {
constexpr Color cyan{107,236,245,255}, purple{199,165,255,255}, rose{255,116,136,255};
constexpr Color ink{13,22,39,217}, white{228,241,250,255};
using A=TouchAction;

Rectangle rect(ScreenRect r) { return {r.x,r.y,r.width,r.height}; }
void text(const char *label,float x,float y,int size,Color color) {
    DrawText(label,static_cast<int>(x),static_cast<int>(y),size,color);
}

void panel(ScreenRect bounds) {
    DrawRectangleRec(rect(bounds),ink);
    DrawRectangleLinesEx(rect(bounds),1,Fade(cyan,.56f));
}

const char *label(A action,const MobileSettings &settings,const Expedition &expedition) {
    switch (action) {
        case A::Jump: return "JUMP";
        case A::Sprint: return "RUN";
        case A::Crouch: return "CROUCH";
        case A::Interact: return "USE";
        case A::Echo: return "ECHO";
        case A::View: return "VIEW";
        case A::Inventory: return "KIT";
        case A::Map: return "MAP";
        case A::Pause: return "II";
        case A::Resume: return "RESUME";
        case A::Quit: return "QUIT";
        case A::Quality: return TextFormat("QUALITY  %s",quality_name(settings.quality).data());
        case A::FrameRate: return TextFormat("TARGET  %d",settings.fps);
        case A::Distance: return settings.distance==0 ? "RANGE AUTO":settings.distance==1 ? "RANGE NEAR":"RANGE FAR";
        case A::Master: return TextFormat("MASTER  %d%%",static_cast<int>(std::round(settings.audio.master*100.f)));
        case A::Music: return TextFormat("MUSIC  %d%%",static_cast<int>(std::round(settings.audio.music*100.f)));
        case A::Effects: return TextFormat("SFX  %d%%",static_cast<int>(std::round(settings.audio.effects*100.f)));
        case A::Mute: return settings.audio.muted ? "UNMUTE":"MUTE";
        case A::Rain: return settings.rain ? "RAIN  ON":"RAIN  OFF";
        case A::Health: return TextFormat("MEDKIT  %u",expedition.health_supplies);
        case A::Energy: return TextFormat("ENERGY CELL  %u",expedition.energy_supplies);
    }
    return "";
}

void map(const City &city,const Exploration &exploration,const Expedition &expedition,ScreenRect box,
         Vec3 feet,float yaw,bool expanded,int font) {
    panel(box);
    const bool under=feet.y<-1.5f;
    const float ratio=box.width/(under ? 57.f:177.f);
    const Vec3 center=under ? Vec3{35,0,62}:Vec3{};
    const auto point=[&](Vec3 p) {
        return Vector2{box.x+box.width*.5f+(p.x-center.x)*ratio,
                       box.y+box.height*.5f+(p.z-center.z)*ratio};
    };
    BeginScissorMode(static_cast<int>(box.x+2),static_cast<int>(box.y+2),
                     static_cast<int>(box.width-4),static_cast<int>(box.height-4));
    const auto plot=[&](Bounds b) {
        const auto a=point(b.min),z=point(b.max);
        DrawRectangleRec({a.x,a.y,std::max(1.f,z.x-a.x),std::max(1.f,z.y-a.y)},{55,84,108,255});
    };
    if (under) {
        for (const auto &bounds:city.solids)
            if (bounds.max.y>=-4.13f && bounds.max.y<=-3.76f && bounds.min.z>43) plot(bounds);
    } else for (const auto &road:city.roads) plot(road);
    for (std::size_t i=0;i<landmarks.size();++i) {
        const auto &site=landmarks[i];
        if ((site.secret && !exploration.known(i)) || under!=(site.location.y<-1.5f)) continue;
        const auto p=point(site.location);
        DrawCircleV(p,site.checkpoint ? 3.5f:2.5f,exploration.known(i) ? cyan:purple);
        if (expanded) text(site.name.data(),p.x+5,p.y-3,font,white);
    }
    if (under && expedition.signal!=SignalStage::Complete) {
        const auto relay=point(signal_relay);
        DrawCircleV(relay,4,purple);
        if (expanded) text("Rainline relay",relay.x+5,relay.y-3,font,purple);
    }
    const auto here=point(feet);
    DrawCircleV(here,3,WHITE);
    DrawLineV(here,{here.x-std::sin(yaw)*10,here.y-std::cos(yaw)*10},WHITE);
    EndScissorMode();
}
} // namespace

void draw_mobile(const TouchLayout &layout,TouchScreen screen,const TouchFrame &input,const MobileSettings &settings,
                 const City &city,const Exploration &exploration,const Expedition &expedition,const OperatorState &player,
                 const EchoVision &vision,Detection detection,Vec3 feet,float yaw,std::string_view notice,const Action *action,unsigned hostiles,bool first_person) {
    const auto r=layout.safe;
    const float s=layout.scale;
    const int small=std::max(10,static_cast<int>(13*s)),large=std::max(16,static_cast<int>(25*s));
    const float left=r.x+18*s,top=r.y+15*s,right=r.x+r.width;
    const float cx=r.x+r.width*.5f,cy=r.y+r.height*.5f;
    if (screen==TouchScreen::Play) {
        if (first_person) {
            DrawLineV({cx-7*s,cy},{cx-2*s,cy},cyan);
            DrawLineV({cx+2*s,cy},{cx+7*s,cy},cyan);
            DrawLineV({cx,cy-7*s},{cx,cy-2*s},cyan);
            DrawLineV({cx,cy+2*s},{cx,cy+7*s},cyan);
        }
        panel({left,top,232*s,105*s});
        text("ECHO CITY",left+10*s,top+7*s,large,cyan);
        text(TextFormat("%d FPS",GetFPS()),left+173*s,top+11*s,small,white);
        const auto bar=[&](float y,float value,Color color,const char *name) {
            text(TextFormat("%s %.0f%%",name,value),left+10*s,y,small,white);
            DrawRectangleRec({left+10*s,y+16*s,211*s,4*s},Fade(color,.25f));
            DrawRectangleRec({left+10*s,y+16*s,211*s*std::clamp(value/100.f,0.f,1.f),4*s},color);
        };
        bar(top+39*s,player.health,rose,"HEALTH");
        bar(top+61*s,player.energy,cyan,"ENERGY");
        constexpr std::array threat{"HIDDEN","SUSPICIOUS","DETECTED","PURSUED"};
        text(threat[static_cast<unsigned>(detection)],left+10*s,top+85*s,small,
             detection==Detection::Hidden ? cyan:rose);
        text(vision.active() ? TextFormat("ECHO  %u HOSTILES",hostiles):
             vision.cooldown()>0 ? TextFormat("ECHO %.1fs",vision.cooldown()):
             player.energy>=20 ? "ECHO READY":"ECHO LOW ENERGY",
             left+120*s,top+85*s,small,purple);
        map(city,exploration,expedition,{right-147*s,top+55*s,128*s,128*s},feet,yaw,false,small);
        const float mission_x=left+244*s;
        text(mission_text(expedition.mission).data(),mission_x,top+56*s,small,cyan);
        text(nexus_text(expedition.nexus).data(),mission_x,top+72*s,small,rose);
        text(signal_text(expedition.signal).data(),mission_x,top+88*s,small,purple);
        if (action) {
            const char *hint=expedition.allowed(*action) ? action->label.data():"CLEARANCE REQUIRED";
            text(hint,cx-static_cast<float>(MeasureText(hint,small))*.5f,r.y+r.height-51*s,small,white);
        }
        if (!notice.empty()) text(notice.data(),left,top+111*s,small,cyan);
        const auto j=layout.joystick;
        const Vector2 at{j.x+j.width*.5f,j.y+j.height*.5f};
        DrawCircleV(at,j.width*.5f,Fade(ink,.52f));
        DrawCircleLinesV(at,j.width*.5f,Fade(cyan,.62f));
        DrawCircleV({at.x+input.right*j.width*.29f,at.y-input.forward*j.height*.29f},j.width*.20f,Fade(cyan,.49f));
    } else {
        DrawRectangleRec(rect(r),{8,14,25,220});
        if (screen==TouchScreen::Pause) {
            panel({cx-197*s,cy-163*s,394*s,288*s});
            text("PAUSED",cx-178*s,cy-153*s,large,cyan);
        } else if (screen==TouchScreen::Map) {
            const float size=std::min(r.height-36*s,r.width-115*s);
            map(city,exploration,expedition,{cx-size*.5f,cy-size*.5f,size,size},feet,yaw,true,small);
        } else {
            panel({cx-166*s,cy-92*s,332*s,190*s});
            text("RAVEN / INVENTORY",cx-144*s,cy-72*s,large,cyan);
            text(TextFormat("RECOVERIES  %u",expedition.recovered),cx-144*s,cy-30*s,small,white);
            text(TextFormat("ASTER CARD %s   RAINLINE CARD %s",expedition.has_card() ? "YES":"--",
                            expedition.taken(24) ? "YES":"--"),cx-144*s,cy-10*s,small,purple);
        }
    }
    for (const auto &button:layout.controls()) {
        const auto b=button.rect;
        const char *caption=(screen!=TouchScreen::Play && (button.action==A::Map || button.action==A::Inventory))
                            ? "CLOSE":label(button.action,settings,expedition);
        DrawRectangleRec(rect(b),input.down(button.action) ? Fade(cyan,.56f):Fade(ink,.77f));
        DrawRectangleLinesEx(rect(b),1,button.action==A::Echo ? purple:Fade(cyan,.73f));
        text(caption,b.x+(b.width-static_cast<float>(MeasureText(caption,small)))*.5f,
             b.y+(b.height-static_cast<float>(small))*.5f,small,white);
    }
}
} // namespace echo
