/*
 * SPDX-FileCopyrightText: 2026 The vermeer bring-up authors
 * SPDX-License-Identifier: Apache-2.0
 */

package org.vermeer.xiaomi.fodbridge;

import android.content.Context;
import android.hardware.biometrics.BiometricStateListener;
import android.hardware.fingerprint.FingerprintManager;
import android.os.Handler;
import android.os.HandlerThread;
import android.os.IHwBinder;
import android.os.RemoteException;
import android.util.Log;

import vendor.xiaomi.hardware.fingerprintextension.V1_0.IXiaomiFingerprint;

import java.util.NoSuchElementException;

/**
 * Feeds the fingerprint state to the FodEngine of the stock Xiaomi mfp-daemon.
 *
 * The stock fingerprint HAL (mfp-daemon, HIDL 2.1 + IXiaomiFingerprint) drives
 * the under-display sensor itself: it switches the touch panel to FOD mode,
 * waits for the FOD press from the touch driver, turns on the panel local HBM
 * through /dev/mi_display/disp_feature and starts the capture once the display
 * reports the HBM spot as ready. It only arms the touch FOD mode when the
 * HyperOS framework has told it, through IXiaomiFingerprint.extCmd(), that a
 * fingerprint operation runs and the FOD icon is shown. AOSP never sends these
 * commands, so the finger is never seen. This class sends them, keyed on the
 * framework's own fingerprint state.
 *
 * extCmd() commands 1..7 are FodEngine conditions (reverse engineered from
 * mfp-daemon, see the vermeer docs): 1 = FOD icon/animation shown,
 * 2 = color fade, 3 = display power state, 4 = fingerprint operation
 * (0 idle, 1 enroll, 3 authenticate), 5 = lockout. Touch FOD mode is armed
 * when the icon is shown and the operation is enroll or authenticate.
 */
final class FodBridge extends BiometricStateListener implements IHwBinder.DeathRecipient {
    private static final String TAG = "XiaomiFodBridge";

    private static final int CMD_FOD_ICON = 1;
    private static final int CMD_FP_OPERATION = 4;

    private static final int FP_OPERATION_IDLE = 0;
    private static final int FP_OPERATION_ENROLL = 1;
    private static final int FP_OPERATION_AUTHENTICATE = 3;

    private static final long RETRY_DELAY_MS = 1000;
    private static final int MAX_RETRIES = 30;

    private final Context mContext;
    private final Handler mHandler;

    // All fields below are only touched on mHandler's thread.
    private IXiaomiFingerprint mDaemon;
    private int mState = STATE_IDLE;
    private int mRetries;
    private final Runnable mRetryApply = this::apply;

    FodBridge(Context context) {
        mContext = context;
        HandlerThread thread = new HandlerThread(TAG);
        thread.start();
        mHandler = new Handler(thread.getLooper());
    }

    void start() {
        FingerprintManager fpm = mContext.getSystemService(FingerprintManager.class);
        if (fpm == null) {
            Log.e(TAG, "No FingerprintManager, not starting");
            return;
        }
        fpm.registerBiometricStateListener(this);
        Log.i(TAG, "Listening for fingerprint state changes");
        mHandler.post(this::apply);
    }

    @Override
    public void onStateChanged(int newState) {
        mHandler.post(() -> {
            mState = newState;
            mRetries = 0;
            apply();
        });
    }

    @Override
    public void serviceDied(long cookie) {
        // mfp-daemon restarted and lost its conditions: send them again.
        mHandler.post(() -> {
            Log.w(TAG, "IXiaomiFingerprint died");
            mDaemon = null;
            mRetries = 0;
            apply();
        });
    }

    private static int toOperation(int state) {
        switch (state) {
            case STATE_ENROLLING:
                return FP_OPERATION_ENROLL;
            case STATE_KEYGUARD_AUTH:
            case STATE_BP_AUTH:
            case STATE_AUTH_OTHER:
                return FP_OPERATION_AUTHENTICATE;
            default:
                return FP_OPERATION_IDLE;
        }
    }

    private void apply() {
        mHandler.removeCallbacks(mRetryApply);
        IXiaomiFingerprint daemon = getDaemon();
        if (daemon == null) {
            retry();
            return;
        }
        int operation = toOperation(mState);
        try {
            if (operation != FP_OPERATION_IDLE) {
                extCmd(daemon, CMD_FP_OPERATION, operation);
                extCmd(daemon, CMD_FOD_ICON, 1);
            } else {
                extCmd(daemon, CMD_FOD_ICON, 0);
                extCmd(daemon, CMD_FP_OPERATION, FP_OPERATION_IDLE);
            }
        } catch (RemoteException e) {
            Log.e(TAG, "extCmd failed", e);
            mDaemon = null;
            retry();
        }
    }

    private static void extCmd(IXiaomiFingerprint daemon, int cmd, int param)
            throws RemoteException {
        int ret = daemon.extCmd(cmd, param);
        Log.d(TAG, "extCmd(" + cmd + ", " + param + ") = " + ret);
    }

    private void retry() {
        if (mRetries++ < MAX_RETRIES) {
            mHandler.postDelayed(mRetryApply, RETRY_DELAY_MS);
        } else {
            Log.e(TAG, "Giving up on IXiaomiFingerprint until the next state change");
        }
    }

    private IXiaomiFingerprint getDaemon() {
        if (mDaemon != null) {
            return mDaemon;
        }
        try {
            // No hwservicemanager wait (retry = false): retry() polls instead.
            IXiaomiFingerprint daemon = IXiaomiFingerprint.getService(false);
            if (daemon != null) {
                daemon.linkToDeath(this, 0);
                mDaemon = daemon;
            }
        } catch (NoSuchElementException | RemoteException e) {
            Log.w(TAG, "IXiaomiFingerprint not available: " + e);
        }
        return mDaemon;
    }
}
