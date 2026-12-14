#include "interface.h"

#include <algorithm>
#include <cmath>

namespace echo {
namespace {

constexpr Color ink{9, 17, 28, 232}, seam{48, 78, 97, 255}, text{228, 239, 246, 255};
constexpr Color muted_text{155, 181, 199, 255}, cyan{97, 236, 248, 255}, coral{241, 131, 142, 255};

void framed(Rectangle box) {
    DrawRectangleRec(box, ink);
    DrawRectangleLinesEx(box, 1, seam);
    DrawRectangleRec({box.x, box.y, 3, box.height}, cyan);
}

void gauge(int x, int y, int width, const char *name, float value, Color accent) {
    DrawText(name, x, y, 13, muted_text);
    const char *amount = TextFormat("%d", static_cast<int>(std::lround(value)));
    DrawText(amount, x + width - MeasureText(amount, 15), y-1, 15, accent);
    DrawRectangle(x, y+18, width, 5, {41,55,73,255});
    DrawRectangle(x, y+18, static_cast<int>(static_cast<float>(width)*std::clamp(value,0.f,100.f)*.01f),
                  5, accent);
}

void button(Rectangle box, const char *label, bool selected) {
    const bool focus = selected || CheckCollisionPointRec(GetMousePosition(), box);
    DrawRectangleRec(box, focus ? Color{34,77,93,255} : Color{22,38,52,255});
    DrawRectangleLinesEx(box, 1, focus ? cyan : seam);
    const int text_x = static_cast<int>(box.x + (box.width - static_cast<float>(MeasureText(label, 17))) * .5f);
    DrawText(label, text_x, static_cast<int>(box.y)+11, 17, text);
}

} // namespace

PauseLayout pause_layout(int width, int height) {
    const float w = std::min(356.f, static_cast<float>(width) - 24.f);
    const float x = (static_cast<float>(width)-w)*.5f, y = (static_cast<float>(height)-293.f)*.5f;
    return {{x,y,w,293}, {x+20,y+78,w-40,40}, {x+20,y+128,w-40,40}};
}

void draw_interface(const OperatorState &state, const lam::three::CharacterBody &body,
                    lam::three::ViewMode camera, lam::three::RenderStats stats, unsigned long long ticks,
                    bool debug,bool paused,Quality quality,const AudioSettings &audio,AudioBus bus,
                    float sensitivity,MenuItem selected) {
    const int width = GetScreenWidth(), height = GetScreenHeight();
    const auto first_person = camera == lam::three::ViewMode::FirstPerson;
    framed({20,20,244,56});
    DrawText("ECHO CITY", 33, 27, 25, text);
    DrawText("THE SILENT APOCALYPSE", 34, 54, 12, muted_text);

    if (width >= 440) {
        framed({static_cast<float>(width-156),20,136,56});
        DrawText(TextFormat("%d FPS", GetFPS()), width-142, 29, 18, cyan);
        DrawText(first_person ? "FIRST PERSON" : "THIRD PERSON", width-142, 53, 11, muted_text);
    }

    framed({20,static_cast<float>(height-113),242,93});
    gauge(34,height-101,212,"RAVEN  /  HEALTH",state.health,coral);
    gauge(34,height-67,212,"SUIT ENERGY",state.energy,cyan);
    if (width >= 760) {
        constexpr char controls[] = "WASD Move   SHIFT Sprint   SPACE Jump   C Crouch   V View   ESC Menu";
        const int box_width = MeasureText(controls, 12)+28;
        framed({static_cast<float>(width-box_width-20),static_cast<float>(height-53),
                static_cast<float>(box_width),33});
        DrawText(controls,width-box_width-6,height-42,12,muted_text);
    }

    if (first_person && !paused) {
        DrawLine(width/2-6,height/2,width/2-2,height/2,cyan);
        DrawLine(width/2+2,height/2,width/2+6,height/2,cyan);
        DrawLine(width/2,height/2-6,width/2,height/2-2,cyan);
        DrawLine(width/2,height/2+2,width/2,height/2+6,cyan);
    }
    if (debug) {
        framed({20,88,320,111});
        DrawText(TextFormat("XYZ  %.2f / %.2f / %.2f",body.feet.x,body.feet.y,body.feet.z),34,103,14,text);
        DrawText(TextFormat("%s  |  %llu ticks",body.grounded ? "Grounded" : "Airborne",ticks),34,124,14,text);
        DrawText(TextFormat("%zu drawn  %zu culled  %zu tris",stats.meshes,stats.culled,stats.triangles),34,145,14,text);
        DrawText(TextFormat("%s  |  Mouse look %.0f%%",quality_name(quality).data(),sensitivity*100.f),
                 34,166,14,cyan);
    }
    if (!paused) return;

    DrawRectangle(0,0,width,height,{6,10,19,166});
    const auto layout = pause_layout(width,height);
    const int x = static_cast<int>(layout.panel.x), y = static_cast<int>(layout.panel.y);
    framed(layout.panel);
    DrawText("PAUSED",x+20,y+22,30,text);
    button(layout.resume,"Resume",selected == MenuItem::Resume);
    button(layout.quit,"Quit to desktop",selected == MenuItem::Quit);
    DrawText(TextFormat("F2  %s   M  %s   R  Rain",quality_name(quality).data(),audio.muted ? "Muted":"Sound on"),
             x+20,y+186,13,muted_text);
    DrawText(TextFormat("1 Master %d   2 Music %d   3 Effects %d",
             static_cast<int>(audio.master*100.f+.5f),static_cast<int>(audio.music*100.f+.5f),
             static_cast<int>(audio.effects*100.f+.5f)),x+20,y+208,13,muted_text);
    const char *selected_bus=bus==AudioBus::Master ? "Master" : bus==AudioBus::Music ? "Music":"Effects";
    DrawText(TextFormat("[ / ]  Adjust %s volume",selected_bus),x+20,y+230,13,cyan);
    DrawText(TextFormat("- / =  Mouse sensitivity  %.0f%%",sensitivity*100.f),x+20,y+253,13,muted_text);
}


void draw_exploration(const City &city,const Exploration &exploration,Vec3 feet,float yaw,bool expanded,bool paused) {
    if (paused) return;
    const int width=GetScreenWidth(),height=GetScreenHeight();
    const auto name=location_name(feet);
    const auto direction=compass(yaw);
    const char *location=TextFormat("%s    %s",direction.data(),name.data());
    const int text_width=MeasureText(location,16);
    DrawRectangle((width-text_width)/2-12,17,text_width+24,28,ink);
    DrawText(location,(width-text_width)/2,24,16,cyan);
    constexpr Color trail{77,119,142,255}, mass{49,66,87,255}, target{221,174,100,255};
    const bool underground=audio_zone(feet)==Zone::Metro;
    const float size=expanded ? static_cast<float>(std::min(width-36,height-110)):148.f;
    const float x=expanded ? (static_cast<float>(width)-size)*.5f:static_cast<float>(width)-size-20.f;
    const float y=expanded ? (static_cast<float>(height)-size)*.5f:90.f;
    const Rectangle panel{x,y,size,size+27.f};
    framed(panel);
    const float inset=7.f;
    const Rectangle map{x+inset,y+inset,size-2*inset,size-2*inset};
    const float scale=std::min(map.width/162.f,map.height/172.f);
    const auto point=[&](Vec3 p) {
        return Vector2{map.x+map.width*.5f+p.x*scale,map.y+map.height*.5f+(p.z+1)*scale};
    };
    const auto stamp=[&](Bounds b,Color tint) {
        const Vector2 a=point(b.min),c=point(b.max);
        DrawRectangleRec({a.x,a.y,std::max(1.f,c.x-a.x),std::max(1.f,c.y-a.y)},tint);
    };
    BeginScissorMode(static_cast<int>(map.x),static_cast<int>(map.y),
                     static_cast<int>(map.width),static_cast<int>(map.height));
    if (underground) {
        for (const auto &b:city.solids)
            if (b.max.y <= -3.76f && b.max.y >= -4.13f && b.min.z>43.f) stamp(b,trail);
    } else {
        for (const auto &b:city.roads) stamp(b,trail);
        for (const auto &b:city.solids) {
            const float w=b.max.x-b.min.x, d=b.max.z-b.min.z;
            if (b.min.y<=.1f && b.max.y>2.1f && w>2.f && d>2.f && w<30 && d<35) stamp(b,mass);
        }
    }
    for (std::size_t i=0;i<landmarks.size();++i) {
        const auto &landmark=landmarks[i];
        const bool known=exploration.known(i);
        if (landmark.secret && !known) continue;
        if (underground!=(landmark.location.y<-1.f)) continue;
        const auto p=point(landmark.location);
        DrawCircleV(p,i==exploration.checkpoint_index ? 4.5f:3.f,known ? cyan:target);
        if (expanded) DrawText(landmark.name.data(),static_cast<int>(p.x)+6,static_cast<int>(p.y)-4,10,text);
    }
    const auto p=point(feet);
    DrawCircleV(p,3,WHITE);
    DrawLineV(p,{p.x-std::sin(yaw)*9.f,p.y-std::cos(yaw)*9.f},WHITE);
    EndScissorMode();
    const char *progress=exploration.complete() ? "SURVEY COMPLETE" :
        TextFormat("SURVEY  %u/%u",exploration.count(),required_discoveries);
    DrawText(progress,static_cast<int>(x)+10,static_cast<int>(y+size)+5,12,cyan);
    for (const auto &entry:city.doors) {
        if (!entry.motion.near(feet)) continue;
        const char *hint=entry.motion.open ? "[E] CLOSE ACCESS":"[E] OPEN ACCESS";
        const int w=MeasureText(hint,15);
        DrawRectangle((width-w)/2-12,height-114,w+24,27,ink);
        DrawText(hint,(width-w)/2,height-108,15,cyan);
        break;
    }
}

void draw_weather(double time,Quality quality) {
    const int width=GetScreenWidth(),height=GetScreenHeight();
    if (width<=0 || height<=0) return;
    const float w=static_cast<float>(width),h=static_cast<float>(height);
    const float phase=static_cast<float>(std::fmod(time,171.0));
    const unsigned count=quality==Quality::Low ? 34u:quality==Quality::High ? 104u:68u;
    for (unsigned i=0;i<count;++i) {
        const float n=static_cast<float>(i);
        const float x=std::fmod(w+n*297.71f+phase*(31.f+static_cast<float>(i%7)*6.f),w);
        const float y=std::fmod(h+n*131.29f+phase*(395.f+static_cast<float>(i%6)*71.f),h);
        DrawLineV({x,y},{x-4.f,y-13.f-static_cast<float>(i%8)},{132,182,217,60});
    }
}

} // namespace echo
