package com.namangoyal.echocity;

import android.app.NativeActivity;
import android.content.pm.ApplicationInfo;
import android.graphics.Insets;
import android.media.AudioAttributes;
import android.media.AudioFocusRequest;
import android.media.AudioManager;
import android.os.Build;
import android.os.Bundle;
import android.view.DisplayCutout;
import android.view.View;
import android.view.WindowInsets;
import android.view.WindowInsetsController;
import android.view.WindowManager;

public final class EchoActivity extends NativeActivity {
    static {
        System.loadLibrary("EchoCity");
    }

    private static native void sendPractice(boolean enabled, boolean combat);
    private static native void sendStorage(String path);
    private static native void sendForeground(boolean active);
    private static native void sendInsets(int left, int top, int right, int bottom, int width, int height);
    private static native void sendAudioFocus(boolean ownsFocus);
    private static native void sendBack();
    private static native void sendDevice(String model, int api);

    private AudioManager audio;
    private AudioFocusRequest audioRequest;
    private boolean resumed;

    @Override public void onCreate(Bundle state) {
        final boolean debug = (getApplicationInfo().flags & ApplicationInfo.FLAG_DEBUGGABLE) != 0;
        sendPractice(debug && getIntent().getBooleanExtra("practice", false),
                     debug && getIntent().getBooleanExtra("combat_training", false));
        sendDevice(Build.MODEL, Build.VERSION.SDK_INT);
        sendStorage(getFilesDir().getAbsolutePath());
        sendForeground(false);
        sendAudioFocus(false);
        super.onCreate(state);
        setVolumeControlStream(AudioManager.STREAM_MUSIC);
        audio = getSystemService(AudioManager.class);
        audioRequest = new AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN)
            .setAudioAttributes(new AudioAttributes.Builder()
                .setUsage(AudioAttributes.USAGE_GAME).setContentType(AudioAttributes.CONTENT_TYPE_MUSIC).build())
            .setWillPauseWhenDucked(true)
            .setAcceptsDelayedFocusGain(true)
            .setOnAudioFocusChangeListener(change -> sendAudioFocus(resumed && change == AudioManager.AUDIOFOCUS_GAIN))
            .build();

        if (Build.VERSION.SDK_INT >= 28) {
            WindowManager.LayoutParams params = getWindow().getAttributes();
            params.layoutInDisplayCutoutMode = Build.VERSION.SDK_INT >= 30
                ? WindowManager.LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_ALWAYS
                : WindowManager.LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_SHORT_EDGES;
            getWindow().setAttributes(params);
        }
        View decor = getWindow().getDecorView();
        decor.setOnApplyWindowInsetsListener((view, insets) -> {
            updateInsets(view, insets);
            return view.onApplyWindowInsets(insets);
        });
        decor.addOnLayoutChangeListener((v, l, t, r, b, oldL, oldT, oldR, oldB) -> {
            final WindowInsets insets = v.getRootWindowInsets();
            if (insets != null) updateInsets(v, insets);
        });
        immersive();
    }

    private void updateInsets(View view, WindowInsets insets) {
        int left = 0, top = 0, right = 0, bottom = 0;
        if (Build.VERSION.SDK_INT >= 28) {
            DisplayCutout cutout = insets.getDisplayCutout();
            if (cutout != null) {
                left = cutout.getSafeInsetLeft();
                top = cutout.getSafeInsetTop();
                right = cutout.getSafeInsetRight();
                bottom = cutout.getSafeInsetBottom();
            }
        }
        if (Build.VERSION.SDK_INT >= 30) {
            Insets gestures = insets.getInsets(WindowInsets.Type.mandatorySystemGestures());
            left = Math.max(left, gestures.left);
            top = Math.max(top, gestures.top);
            right = Math.max(right, gestures.right);
            bottom = Math.max(bottom, gestures.bottom);
        }
        sendInsets(left, top, right, bottom, view.getWidth(), view.getHeight());
    }

    private void immersive() {
        if (Build.VERSION.SDK_INT >= 30) {
            WindowInsetsController insets = getWindow().getInsetsController();
            if (insets != null) {
                insets.hide(WindowInsets.Type.systemBars());
                insets.setSystemBarsBehavior(WindowInsetsController.BEHAVIOR_SHOW_TRANSIENT_BARS_BY_SWIPE);
            }
        } else {
            getWindow().getDecorView().setSystemUiVisibility(View.SYSTEM_UI_FLAG_FULLSCREEN
                | View.SYSTEM_UI_FLAG_HIDE_NAVIGATION | View.SYSTEM_UI_FLAG_IMMERSIVE_STICKY
                | View.SYSTEM_UI_FLAG_LAYOUT_STABLE | View.SYSTEM_UI_FLAG_LAYOUT_FULLSCREEN
                | View.SYSTEM_UI_FLAG_LAYOUT_HIDE_NAVIGATION);
        }
    }

    @Override public void onResume() {
        super.onResume();
        immersive();
        resumed = true;
        sendForeground(true);
        if (hasWindowFocus()) requestAudioFocus();
    }

    @Override public void onWindowFocusChanged(boolean focused) {
        super.onWindowFocusChanged(focused);
        if (focused) {
            immersive();
            getWindow().getDecorView().requestApplyInsets();
            requestAudioFocus();
        }
    }

    private void requestAudioFocus() {
        if (resumed && audio != null && audioRequest != null)
            sendAudioFocus(audio.requestAudioFocus(audioRequest) == AudioManager.AUDIOFOCUS_REQUEST_GRANTED);
    }

    @Override public void onPause() {
        resumed = false;
        sendForeground(false);
        sendAudioFocus(false);
        if (audio != null) audio.abandonAudioFocusRequest(audioRequest);
        super.onPause();
    }

    @Override public void onBackPressed() {
        sendBack();
    }
}
