package android.app.admin;

import android.content.ComponentName;
import java.util.HashMap;
import java.util.Map;

/** Stateful platform fake: omitted setters preserve existing policy. */
public final class DevicePolicyManager {
    public boolean owner = true;
    public boolean outgoingBlocked;
    public int accountWrites;
    public int userRestrictionWrites;
    public final Map<String, Boolean> accounts = new HashMap<>();

    public boolean isDeviceOwnerApp(String packageName) {
        return owner;
    }

    public void addUserRestriction(ComponentName admin, String restriction) {
        if (!"no_outgoing_calls".equals(restriction)) {
            throw new AssertionError("Unexpected user restriction");
        }
        outgoingBlocked = true;
        userRestrictionWrites++;
    }

    public void setAccountManagementDisabled(ComponentName admin, String type, boolean disabled) {
        accounts.put(type, disabled);
        accountWrites++;
    }
}
