package io.github.jedarden.agentphoneguard;

import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;

/** Re-applies policy at boot and immediately after an update of this package. */
public final class BootReceiver extends BroadcastReceiver {
    @Override
    public void onReceive(Context context, Intent intent) {
        String action = intent == null ? null : intent.getAction();
        if (Intent.ACTION_BOOT_COMPLETED.equals(action)
                || Intent.ACTION_LOCKED_BOOT_COMPLETED.equals(action)
                || Intent.ACTION_MY_PACKAGE_REPLACED.equals(action)) {
            PolicyApplier.applyIfDeviceOwner(context);
        }
    }
}
