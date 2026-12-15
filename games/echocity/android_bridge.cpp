#include "android_bridge.h"

#include <atomic>
#include <mutex>

#include <android/log.h>
#include <jni.h>
#include <lam/core/log.h>

namespace {
std::mutex state_lock;
std::string data_path;
std::array<int,6> insets{};
std::atomic_bool is_foreground=false, has_audio_focus=false, back=false;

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

std::string storage() {
    const std::lock_guard guard(state_lock);
    return data_path;
}

bool foreground() { return is_foreground.load(); }
bool audio_focus() { return has_audio_focus.load(); }
bool consume_back() { return back.exchange(false); }

ScreenRect safe_area(float width,float height) {
    const std::lock_guard guard(state_lock);
    if (insets[4]<=0 || insets[5]<=0) return {0,0,width,height};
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
