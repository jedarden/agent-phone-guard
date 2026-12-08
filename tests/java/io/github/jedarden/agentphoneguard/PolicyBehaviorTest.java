package io.github.jedarden.agentphoneguard;

import android.content.Context;
import android.content.Intent;
import java.util.Arrays;
import java.util.HashMap;
import java.util.List;
import java.util.Map;

/** Tests state transitions, not a reconstruction of the policy implementation. */
public final class PolicyBehaviorTest {
    private static void require(boolean condition, String message) {
        if (!condition) throw new AssertionError(message);
    }

    private static List<String> types(String arg) {
        return arg.isEmpty() ? java.util.Collections.emptyList() : Arrays.asList(arg.split(","));
    }

    private static Context seeded(boolean outgoingBlocked, String unlistedType) {
        Context context = new Context();
        context.manager.outgoingBlocked = outgoingBlocked;
        context.manager.accounts.put("com.google", outgoingBlocked);
        context.manager.accounts.put(unlistedType, true);
        context.manager.accounts.put("com.example.previouslyallowed", false);
        return context;
    }

    public static void main(String[] args) {
        boolean blockCalls = Boolean.parseBoolean(args[0]);
        List<String> disabled = types(args[1]);
        List<String> reenabled = types(args[2]);
        int expectedWrites = disabled.size() + reenabled.size();
        String unlistedType = "com.example.unlisted";
        while (disabled.contains(unlistedType) || reenabled.contains(unlistedType)) {
            unlistedType += ".other";
        }

        // A non-owner must not invoke even one policy setter.
        Context outsider = seeded(false, unlistedType);
        outsider.manager.owner = false;
        Map<String, Boolean> original = new HashMap<>(outsider.manager.accounts);
        require(!PolicyApplier.applyIfDeviceOwner(outsider), "Non-owner returned success");
        require(outsider.manager.accountWrites == 0 && outsider.manager.userRestrictionWrites == 0,
                "Non-owner invoked a policy setter");
        require(original.equals(outsider.manager.accounts) && !outsider.manager.outgoingBlocked,
                "Non-owner changed policy");

        // Both existing and absent call restrictions are exercised. Empty ordinary
        // options must preserve earlier blocks; only explicit enrollment may lift one.
        for (boolean previousCallBlock : new boolean[] { false, true }) {
            Context owner = seeded(previousCallBlock, unlistedType);
            Map<String, Boolean> expected = new HashMap<>(owner.manager.accounts);
            for (String type : disabled) expected.put(type, true);
            for (String type : reenabled) expected.put(type, false);
            require(PolicyApplier.applyIfDeviceOwner(owner), "Owner returned failure");
            require(expected.equals(owner.manager.accounts), "Unexpected account-policy transition");
            require(owner.manager.accounts.get(unlistedType), "Unlisted block was lifted");
            require(owner.manager.outgoingBlocked == (previousCallBlock || blockCalls),
                    "Outgoing-call policy changed incorrectly");
            require(owner.manager.accountWrites == expectedWrites, "Unexpected account-policy writes");
            require(owner.manager.userRestrictionWrites == (blockCalls ? 1 : 0),
                    "Unexpected user-restriction writes");
            PolicyApplier.applyIfDeviceOwner(owner);
            require(expected.equals(owner.manager.accounts), "Repeated policy application changed state");
        }

        BootReceiver receiver = new BootReceiver();
        for (String action : new String[] { Intent.ACTION_BOOT_COMPLETED,
                Intent.ACTION_LOCKED_BOOT_COMPLETED, Intent.ACTION_MY_PACKAGE_REPLACED }) {
            Context owner = seeded(false, unlistedType);
            receiver.onReceive(owner, new Intent(action));
            require(owner.manager.accountWrites == expectedWrites
                    && owner.manager.userRestrictionWrites == (blockCalls ? 1 : 0),
                    "Supported broadcast did not apply policy");
            require(owner.manager.outgoingBlocked == blockCalls, "Broadcast lost outgoing-call policy");
        }
        Context ignored = seeded(false, unlistedType);
        receiver.onReceive(ignored, new Intent("android.intent.action.PACKAGE_REPLACED"));
        receiver.onReceive(ignored, new Intent("android.intent.action.USER_PRESENT"));
        receiver.onReceive(ignored, new Intent(null));
        receiver.onReceive(ignored, null);
        require(ignored.manager.accountWrites == 0 && ignored.manager.userRestrictionWrites == 0,
                "Unrelated broadcast applied policy");
        System.out.println("host-behavior: ok");
    }
}
