/*
 * SPDX-FileCopyrightText: 2026 The vermeer bring-up authors
 * SPDX-License-Identifier: Apache-2.0
 */

package org.vermeer.xiaomi.fodbridge;

import android.app.Application;
import android.os.Handler;
import android.os.HandlerThread;
import android.os.UserHandle;

public class FodBridgeApplication extends Application {
    @Override
    public void onCreate() {
        super.onCreate();
        // Persistent system-uid apps only run for the system user; the
        // fingerprint state is global, so one instance is enough.
        if (UserHandle.myUserId() == UserHandle.USER_SYSTEM) {
            new FodBridge(this).start();

            HandlerThread wakeThread = new HandlerThread("XiaomiFodWake");
            wakeThread.start();
            new ScreenOffWaker(this, new Handler(wakeThread.getLooper())).start();
        }
    }
}
