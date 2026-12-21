/*
 * SPDX-FileCopyrightText: 2026 The vermeer bring-up authors
 * SPDX-License-Identifier: Apache-2.0
 */

package org.vermeer.xiaomi.fodbridge;

import android.app.ActivityManager;
import android.content.Context;
import android.hardware.biometrics.AuthenticationStateListener;
import android.hardware.biometrics.BiometricManager;
import android.hardware.biometrics.BiometricRequestConstants;
import android.hardware.biometrics.BiometricSourceType;
import android.hardware.biometrics.events.AuthenticationAcquiredInfo;
import android.hardware.biometrics.events.AuthenticationErrorInfo;
import android.hardware.biometrics.events.AuthenticationFailedInfo;
import android.hardware.biometrics.events.AuthenticationHelpInfo;
import android.hardware.biometrics.events.AuthenticationStartedInfo;
import android.hardware.biometrics.events.AuthenticationStoppedInfo;
import android.hardware.biometrics.events.AuthenticationSucceededInfo;
import android.hardware.display.DisplayManager;
import android.os.Handler;
import android.os.PowerManager;
import android.os.SystemClock;
import android.provider.Settings;
import android.util.Log;
import android.view.Display;

/**
 * Turns the display on when a finger lands on the under-display sensor while
 * the screen is off, so that the stock FOD flow can finish.
 *
 * With the screen off the lock screen keeps its fingerprint authentication
 * running, FodBridge keeps the mfp-daemon FodEngine armed, and the touch IC
 * reports the FOD press from its suspend gesture mode. The daemon then asks
 * the panel for the local HBM spot and waits about 1.5 s for the panel to
 * report LOCAL_HBM_UI_READY. The panel driver holds a local HBM request that
 * arrives while the panel is powered off and replays it on the next power
 * on, but nothing powers the panel on: HyperOS does that in its framework on
 * the daemon's "finger down" acquired message, and AOSP SystemUI only does it
 * for a one-shot doze "UDFPS long press" sensor, which the stock sensor HAL
 * does not have. The capture therefore timed out (GF_ERROR_UI_READY_TIMEOUT).
 *
 * This class follows the framework's authentication events and wakes the
 * device (WAKE_REASON_BIOMETRIC, the reason SystemUI uses for the side
 * fingerprint sensor) on the first acquired message of a lock screen
 * authentication while the default display is off. In AOD (doze display
 * states) the panel driver drives the local HBM in its low-power mode
 * itself, so no wake-up is sent there unless {@link #KEY_WAKE_IN_DOZE} is
 * set. The AOSP setting "screen-off fingerprint unlock"
 * (Settings.Secure.SCREEN_OFF_UNLOCK_UDFPS_ENABLED) turns the feature off.
 */
final class ScreenOffWaker extends AuthenticationStateListener.Stub {
    private static final String TAG = "XiaomiFodBridge";

    /** Debug switch (Settings.Secure, int): also wake up from AOD/doze. */
    static final String KEY_WAKE_IN_DOZE = "vermeer_fod_wake_in_doze";

    private static final String WAKE_DETAILS = "org.vermeer.xiaomi.fodbridge:FOD_DOWN";

    /** Ignore further acquired messages of the same touch for this long. */
    private static final long WAKE_DEBOUNCE_MS = 1000;

    private final Context mContext;
    private final Handler mHandler;
    private final PowerManager mPowerManager;
    private final DisplayManager mDisplayManager;
    private final boolean mDefaultOn;

    // Only touched on mHandler's thread.
    private long mLastWakeUptime = -WAKE_DEBOUNCE_MS;

    ScreenOffWaker(Context context, Handler handler) {
        mContext = context;
        mHandler = handler;
        mPowerManager = context.getSystemService(PowerManager.class);
        mDisplayManager = context.getSystemService(DisplayManager.class);
        mDefaultOn = context.getResources().getBoolean(
                com.android.internal.R.bool.config_screen_off_udfps_default_on);
    }

    void start() {
        BiometricManager bm = mContext.getSystemService(BiometricManager.class);
        if (bm == null || mPowerManager == null || mDisplayManager == null) {
            Log.e(TAG, "Missing system services, no screen-off FOD wake-up");
            return;
        }
        bm.registerAuthenticationStateListener(this);
        Log.i(TAG, "Screen-off FOD wake-up armed (default on: " + mDefaultOn + ")");
    }

    private int displayState() {
        Display display = mDisplayManager.getDisplay(Display.DEFAULT_DISPLAY);
        return display != null ? display.getState() : Display.STATE_UNKNOWN;
    }

    private boolean isEnabled(int userId) {
        return Settings.Secure.getIntForUser(mContext.getContentResolver(),
                Settings.Secure.SCREEN_OFF_UNLOCK_UDFPS_ENABLED, mDefaultOn ? 1 : 0, userId) != 0;
    }

    private boolean wakeInDoze(int userId) {
        return Settings.Secure.getIntForUser(mContext.getContentResolver(),
                KEY_WAKE_IN_DOZE, 0, userId) != 0;
    }

    private static boolean isFingerprint(BiometricSourceType type) {
        return type == BiometricSourceType.FINGERPRINT;
    }

    private void onAcquired(int acquiredInfo, int reason) {
        long now = SystemClock.uptimeMillis();
        int state = displayState();
        boolean interactive = mPowerManager.isInteractive();
        // TODO: drop to Log.v once screen-off unlock is confirmed on the device.
        Log.d(TAG, "acquired " + acquiredInfo + " reason " + reason + " display "
                + Display.stateToString(state) + " interactive " + interactive);

        if (reason != BiometricRequestConstants.REASON_AUTH_KEYGUARD || interactive) {
            return;
        }
        if (now - mLastWakeUptime < WAKE_DEBOUNCE_MS) {
            return;
        }
        int userId = ActivityManager.getCurrentUser();
        if (!isEnabled(userId)) {
            Log.i(TAG, "Screen-off fingerprint unlock is off in Settings, not waking");
            return;
        }
        boolean off = state == Display.STATE_OFF;
        boolean doze = Display.isDozeState(state);
        if (!off && !(doze && wakeInDoze(userId))) {
            Log.d(TAG, "Display " + Display.stateToString(state)
                    + ": local HBM runs without a wake-up");
            return;
        }
        mLastWakeUptime = now;
        Log.i(TAG, "FOD touch with the display " + Display.stateToString(state)
                + ": waking up");
        mPowerManager.wakeUp(now, PowerManager.WAKE_REASON_BIOMETRIC, WAKE_DETAILS);
    }

    @Override
    public void onAuthenticationAcquired(AuthenticationAcquiredInfo info) {
        if (!isFingerprint(info.getBiometricSourceType())) {
            return;
        }
        final int acquiredInfo = info.getAcquiredInfo();
        final int reason = info.getRequestReason();
        mHandler.post(() -> onAcquired(acquiredInfo, reason));
    }

    @Override
    public void onAuthenticationStarted(AuthenticationStartedInfo info) {
        if (isFingerprint(info.getBiometricSourceType())) {
            Log.d(TAG, "auth started, reason " + info.getRequestReason());
        }
    }

    @Override
    public void onAuthenticationStopped(AuthenticationStoppedInfo info) {
        if (isFingerprint(info.getBiometricSourceType())) {
            Log.d(TAG, "auth stopped, reason " + info.getRequestReason());
        }
    }

    @Override
    public void onAuthenticationSucceeded(AuthenticationSucceededInfo info) {
        if (isFingerprint(info.getBiometricSourceType())) {
            Log.d(TAG, "auth succeeded, reason " + info.getRequestReason());
        }
    }

    @Override
    public void onAuthenticationFailed(AuthenticationFailedInfo info) {
        if (isFingerprint(info.getBiometricSourceType())) {
            Log.d(TAG, "auth failed, reason " + info.getRequestReason());
        }
    }

    @Override
    public void onAuthenticationError(AuthenticationErrorInfo info) {
        if (isFingerprint(info.getBiometricSourceType())) {
            Log.d(TAG, "auth error " + info.getErrCode() + ", reason " + info.getRequestReason());
        }
    }

    @Override
    public void onAuthenticationHelp(AuthenticationHelpInfo info) {
    }
}
