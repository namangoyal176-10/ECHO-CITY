#include "audio_model.h"

#include <algorithm>
#include <cmath>

namespace echo {

float protect_audio_peak(float sample) {
    const float magnitude=std::abs(sample);
    if (magnitude<=.72f) return sample;
    constexpr float range=.26f;
    return std::copysign(.72f+range*(1.f-std::exp(-(magnitude-.72f)/range)),sample);
}

void AudioSettings::adjust(AudioBus bus,float delta) {
    float &channel = bus==AudioBus::Master ? master : bus==AudioBus::Music ? music : effects;
    channel=std::clamp(channel+delta,0.f,1.f);
}

float AudioSettings::level(AudioBus bus) const {
    return bus==AudioBus::Master ? master : bus==AudioBus::Music ? music : effects;
}

Stereo spatial_gain(Vec3 source,Vec3 listener,float yaw,float max_distance) {
    const Vec3 offset=source-listener;
    const float distance=std::sqrt(lam::three::dot(offset,offset));
    if (max_distance<=0 || distance>=max_distance) return {};
    const float horizontal=std::hypot(offset.x,offset.z);
    const float pan=horizontal>0.0001f ?
        std::clamp((offset.x*std::cos(yaw)-offset.z*std::sin(yaw))/horizontal,-1.f,1.f):0.f;
    const float fade=1.f-distance/max_distance;
    const float attenuation=fade*fade;
    return {attenuation*std::sqrt(.5f*(1.f-pan)),attenuation*std::sqrt(.5f*(1.f+pan))};
}

void ZoneBlend::step(Zone zone,float seconds) {
    if (seconds<=0) return;
    const float blend=1.f-std::exp(-1.35f*seconds);
    for (std::size_t i=0;i<weights.size();++i)
        weights[i]=std::lerp(weights[i],i==static_cast<std::size_t>(zone) ? 1.f:0.f,blend);
}

void ZoneBlend::shelter(bool inside,float seconds) {
    if (seconds<=0) return;
    indoor=std::lerp(indoor,inside ? 1.f:0.f,1.f-std::exp(-2.1f*seconds));
}

} // namespace echo
