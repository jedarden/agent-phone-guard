package android.content;

import android.app.admin.DevicePolicyManager;

public final class Context {
    public final DevicePolicyManager manager = new DevicePolicyManager();

    public <T> T getSystemService(Class<T> type) {
        return type.cast(manager);
    }

    public String getPackageName() {
        return "io.github.jedarden.agentphoneguard";
    }
}
