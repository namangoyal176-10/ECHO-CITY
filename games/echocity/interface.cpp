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
    const float x = (static_cast<float>(width)-w)*.5f, y = (static_cast<float>(height)-254.f)*.5f;
    return {{x,y,w,254}, {x+20,y+78,w-40,40}, {x+20,y+128,w-40,40}};
}

void draw_interface(const OperatorState &state, const lam::three::CharacterBody &body,
                    lam::three::ViewMode camera, lam::three::RenderStats stats, unsigned long long ticks,
                    bool debug, bool paused, bool low_quality, bool muted, float sensitivity, MenuItem selected) {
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
        DrawText(TextFormat("%s  |  Mouse look %.0f%%",low_quality ? "LOW" : "STANDARD",sensitivity*100.f),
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
    DrawText(TextFormat("F2  %s quality   M  %s",low_quality ? "Low" : "Standard",muted ? "Muted" : "Sound on"),
             x+20,y+191,13,muted_text);
    DrawText(TextFormat("- / =  Mouse sensitivity  %.0f%%",sensitivity*100.f),x+20,y+218,13,muted_text);
}

} // namespace echo
