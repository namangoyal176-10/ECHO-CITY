#pragma once

#include "audio_model.h"
#include <optional>
#include <string>


namespace echo {

enum class TouchAction : std::uint8_t {
    Jump, Sprint, Crouch, Interact, Echo, View, Inventory, Map, Pause,
    Resume, Quit, Quality, FrameRate, Distance, Master, Music, Effects, Mute, Health, Energy, Rain
};

constexpr std::uint32_t action_bit(TouchAction action) {
    return 1u << static_cast<unsigned>(action);
}

struct TouchPoint { int id; float x,y; };
struct ScreenRect {
    float x=0,y=0,width=0,height=0;
    bool contains(float px,float py) const;
};

struct TouchButton {
    TouchAction action;
    ScreenRect rect;
};

enum class TouchScreen { Play, Pause, Inventory, Map };

struct TouchLayout {
    ScreenRect safe, joystick, camera;
    std::array<TouchButton,10> buttons{};
    unsigned count=0;
    float scale=1;
    std::span<const TouchButton> controls() const { return std::span(buttons).first(count); }
};
TouchLayout touch_layout(ScreenRect safe,TouchScreen screen);

struct TouchFrame {
    float right=0,forward=0,look_x=0,look_y=0;
    std::uint32_t pressed=0,held=0;
    bool hit(TouchAction action) const { return (pressed&action_bit(action))!=0; }
    bool down(TouchAction action) const { return (held&action_bit(action))!=0; }
};

class TouchMapper {
public:
    TouchFrame input(std::span<const TouchPoint> points,const TouchLayout &layout);
    void reset();
private:
    struct Contact {
        int id=-1;
        int role=-1; // -3 camera, -2 joystick, -1 ignored, otherwise TouchAction
        float x=0,y=0;
    };
    std::array<Contact,10> tracked_{};
    bool wait_release_=false;
};

struct MobileSettings {
    Quality quality=Quality::Low;
    int fps=30;
    int distance=0; // Auto, Near, Far
    AudioSettings audio;
    bool rain=false;
    float fog_distance() const;
};

std::string serialize_mobile_settings(const MobileSettings &settings);
std::optional<MobileSettings> parse_mobile_settings(std::string_view text);

struct MobileLifecycle {
    bool playable=false;
    bool audio=false;
    bool update(bool foreground,bool focused,bool surface,bool audio_focus);
};

} // namespace echo
