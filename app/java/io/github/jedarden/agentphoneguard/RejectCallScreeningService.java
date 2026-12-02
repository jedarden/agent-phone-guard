package io.github.jedarden.agentphoneguard;

import android.telecom.Call;
import android.telecom.CallScreeningService;

/**
 * Rejects each incoming call the platform offers for screening. Only the call direction is read.
 */
public final class RejectCallScreeningService extends CallScreeningService {
    @Override
    public void onScreenCall(Call.Details details) {
        // Outgoing calls are left to the platform, which completes their screening itself.
        // Outgoing blocking, when enabled, is a user restriction rather than a screening result.
        if (details.getCallDirection() == Call.Details.DIRECTION_OUTGOING) {
            return;
        }
        // An unknown direction is treated as incoming.
        respondToCall(details, new CallResponse.Builder()
                .setDisallowCall(true)
                .setRejectCall(true)
                .setSkipCallLog(true)
                .setSkipNotification(true)
                .build());
    }
}
