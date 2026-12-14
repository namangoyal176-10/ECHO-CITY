#pragma once

#include "gameplay.h"

#include <array>
#include <cstdint>

#include <raylib.h>

namespace echo {

class Soundscape {
public:
    void start();
    void update(bool muted, bool paused);
    void play(MovementEvents events, bool muted, bool sprinting);
    void stop();

private:
    static constexpr int chunk_size = 4096;
    std::array<Sound, 4> sounds_{};
    AudioStream wind_{};
    std::array<float, chunk_size> samples_{};
    std::uint32_t rng_ = 0x4c82d13u;
    float filter_ = 0;
    float time_ = 0;
    unsigned step_ = 0;
};

} // namespace echo
