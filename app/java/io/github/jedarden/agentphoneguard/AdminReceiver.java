package io.github.jedarden.agentphoneguard;

import android.app.admin.DeviceAdminReceiver;
import android.content.Context;
import android.content.Intent;
import android.os.SystemClock;

/** Device administrator component. Name this class when assigning device ownership. */
public final class AdminReceiver extends DeviceAdminReceiver {
    // The platform enables the administrator before it records device ownership, so this
    // callback can arrive first. Wait briefly, within the broadcast time limit.
    private static final long OWNERSHIP_WAIT_MILLIS = 8_000;
    private static final long OWNERSHIP_POLL_MILLIS = 200;

    @Override
    public void onEnabled(Context context, Intent intent) {
        final Context app = context.getApplicationContext();
        final PendingResult pending = goAsync();
        new Thread() {
            @Override
            public void run() {
                try {
                    long deadline = SystemClock.elapsedRealtime() + OWNERSHIP_WAIT_MILLIS;
                    while (!PolicyApplier.applyIfDeviceOwner(app)
                            && SystemClock.elapsedRealtime() < deadline) {
                        SystemClock.sleep(OWNERSHIP_POLL_MILLIS);
                    }
                } finally {
                    if (pending != null) {
                        pending.finish();
                    }
                }
            }
        }.start();
    }
}
