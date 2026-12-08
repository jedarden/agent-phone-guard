package io.github.jedarden.agentphoneguard;

import android.app.admin.DevicePolicyManager;
import android.content.ComponentName;
import android.content.Context;
import android.os.UserManager;

/** Applies the build-time policy, including only explicitly requested enrollment exceptions. */
final class PolicyApplier {
    private PolicyApplier() {}

    /** Returns false, changing nothing, when this package is not the device owner. */
    static boolean applyIfDeviceOwner(Context context) {
        DevicePolicyManager manager = context.getSystemService(DevicePolicyManager.class);
        if (!manager.isDeviceOwnerApp(context.getPackageName())) {
            return false;
        }
        ComponentName admin = new ComponentName(context, AdminReceiver.class);
        if (PolicyConfig.BLOCK_OUTGOING_CALLS) {
            manager.addUserRestriction(admin, UserManager.DISALLOW_OUTGOING_CALLS);
        }
        for (String accountType : PolicyConfig.DISABLED_ACCOUNT_TYPES) {
            manager.setAccountManagementDisabled(admin, accountType, true);
        }
        for (String accountType : PolicyConfig.REENABLED_ACCOUNT_TYPES) {
            manager.setAccountManagementDisabled(admin, accountType, false);
        }
        return true;
    }
}
