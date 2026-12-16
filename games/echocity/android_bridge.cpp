#include "android_bridge.h"

#include <algorithm>
#include <atomic>
#include <mutex>

#include <android/log.h>
#include <GLES3/gl3.h>
#include <jni.h>
#include <raylib.h>
#include <lam/core/log.h>

namespace {
std::mutex state_lock;
std::string data_path,model;
int api_level=0;
std::array<int,6> insets{};
// Raylib delivers snapshots on the native game thread while polling the looper.
std::array<echo::TouchPacket,64> packets;
std::size_t pending=0;
std::atomic_bool is_foreground=false, has_audio_focus=false, back=false, practice=false, training=false;

class AndroidLog final : public lam::LogSink {
public:
    void write(lam::LogLevel level,std::string_view message) override {
        constexpr std::array priorities{ANDROID_LOG_VERBOSE,ANDROID_LOG_DEBUG,ANDROID_LOG_INFO,ANDROID_LOG_WARN,ANDROID_LOG_ERROR};
        __android_log_print(priorities[static_cast<unsigned>(level)],"EchoCity","%.*s",
                            static_cast<int>(message.size()),message.data());
    }
};
AndroidLog log_sink;
}

namespace echo::android {
void install_logging() { lam::set_log_sink(&log_sink); }

void log_device() {
    const std::lock_guard guard(state_lock);
    const auto gpu=glGetString(GL_RENDERER);
    const auto version=glGetString(GL_VERSION);
    LAM_LOG_INFO("ECHO_DIAGNOSTIC model={} API={} gpu={} version={}",model,api_level,
                 gpu ? reinterpret_cast<const char *>(gpu):"unknown",
                 version ? reinterpret_cast<const char *>(version):"unknown");
}

std::string storage() {
    const std::lock_guard guard(state_lock);
    return data_path;
}

bool practice_requested() { return practice.load(); }
bool training_requested() { return training.load(); }
bool foreground() { return is_foreground.load(); }
bool audio_focus() { return has_audio_focus.load(); }
bool consume_back() { return back.exchange(false); }

std::span<const TouchPacket> drain_touch() {
    const auto result=std::span(packets).first(pending);
    pending=0;
    return result;
}

ScreenRect safe_area(float width,float height) {
    const std::lock_guard guard(state_lock);
    if (insets[4]<=0 || insets[5]<=0 || insets[0]+insets[2]>=insets[4] || insets[1]+insets[3]>=insets[5]) return {0,0,width,height};
    const float sx=width/static_cast<float>(insets[4]),sy=height/static_cast<float>(insets[5]);
    const float left=static_cast<float>(insets[0])*sx,top=static_cast<float>(insets[1])*sy;
    return {left,top,width-left-static_cast<float>(insets[2])*sx,height-top-static_cast<float>(insets[3])*sy};
}
}

extern "C" JNIEXPORT void JNICALL Java_com_namangoyal_echocity_EchoActivity_sendStorage(
    JNIEnv *env,jclass,jstring path) {
    if (const char *utf=env->GetStringUTFChars(path,nullptr)) {
        const std::lock_guard guard(state_lock);
        data_path=utf;
        env->ReleaseStringUTFChars(path,utf);
    }
}

extern "C" JNIEXPORT void JNICALL Java_com_namangoyal_echocity_EchoActivity_sendForeground(
    JNIEnv *,jclass,jboolean active) { is_foreground=active; }

extern "C" JNIEXPORT void JNICALL Java_com_namangoyal_echocity_EchoActivity_sendInsets(
    JNIEnv *,jclass,jint left,jint top,jint right,jint bottom,jint width,jint height) {
    const std::lock_guard guard(state_lock);
    insets={left,top,right,bottom,width,height};
}

extern "C" JNIEXPORT void JNICALL Java_com_namangoyal_echocity_EchoActivity_sendAudioFocus(
    JNIEnv *,jclass,jboolean focus) { has_audio_focus=focus; }

extern "C" JNIEXPORT void JNICALL Java_com_namangoyal_echocity_EchoActivity_sendBack(
    JNIEnv *,jclass) { back=true; }


extern "C" void EchoAndroidTouch(int cancelled,int count,const int *ids,const Vector2 *points) {
    echo::TouchPacket packet;
    packet.cancelled=cancelled!=0;
    packet.count=static_cast<std::size_t>(std::clamp(count,0,static_cast<int>(packet.points.size())));
    for (std::size_t i=0;i<packet.count;++i) packet.points[i]={ids[i],points[i].x,points[i].y};
    const auto same_contacts=[](const echo::TouchPacket &a,const echo::TouchPacket &b) {
        return !a.cancelled && !b.cancelled && a.count==b.count &&
               std::ranges::equal(a.active(),b.active(),{},&echo::TouchPoint::id,&echo::TouchPoint::id);
    };
    // Keep the first snapshot of every contact set and the latest coordinates.
    if (pending>=2 && same_contacts(packets[pending-2],packets[pending-1]) &&
                      same_contacts(packets[pending-1],packet)) {
        packets[pending-1]=packet;
        return;
    }
    if (pending==packets.size()) {
        packets[0]={.cancelled=true};
        pending=1;
    }
    packets[pending++]=packet;
}


extern "C" JNIEXPORT void JNICALL Java_com_namangoyal_echocity_EchoActivity_sendDevice(
    JNIEnv *env,jclass,jstring device,jint api) {
    if (const char *utf=env->GetStringUTFChars(device,nullptr)) {
        const std::lock_guard guard(state_lock);
        model=utf;
        api_level=api;
        env->ReleaseStringUTFChars(device,utf);
    }
}


extern "C" JNIEXPORT void JNICALL Java_com_namangoyal_echocity_EchoActivity_sendPractice(
    JNIEnv *,jclass,jboolean enabled,jboolean combat) { practice=enabled; training=combat; }
