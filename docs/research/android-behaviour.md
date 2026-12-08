# Platform behaviour the app relies on

Read from the Android Open Source Project `main` branch and the API reference on
2026-12-02, with account-enrollment and update-broadcast references checked again
on 2026-12-08. Releases and manufacturer builds may differ.

| Behaviour | Source |
|---|---|
| The outgoing-call restriction still permits emergency calls and can be set by a device owner | [`UserManager.DISALLOW_OUTGOING_CALLS`](https://developer.android.com/reference/android/os/UserManager#DISALLOW_OUTGOING_CALLS) |
| Disabled account management prevents adding or removing accounts of that type | [`DevicePolicyManager.setAccountManagementDisabled`](https://developer.android.com/reference/android/app/admin/DevicePolicyManager#setAccountManagementDisabled(android.content.ComponentName,%20java.lang.String,%20boolean)) |
| Since API 24, device/profile owners can still use AccountManager operations for a disabled type; there is no address parameter on this type policy | [`DevicePolicyManager.setAccountManagementDisabled`](https://developer.android.com/reference/android/app/admin/DevicePolicyManager#setAccountManagementDisabled(android.content.ComponentName,%20java.lang.String,%20boolean)) |
| AccountManager enrollment delegates to the authenticator; the created account name is returned after creation, while request options are authenticator-specific | [`AccountManager.addAccount`](https://developer.android.com/reference/android/accounts/AccountManager#addAccount(java.lang.String,%20java.lang.String,%20java.lang.String[],%20android.os.Bundle,%20android.app.Activity,%20android.accounts.AccountManagerCallback,%20android.os.Handler)) |
| `MY_PACKAGE_REPLACED` is a protected system broadcast delivered only to the replaced package, without requiring an exported receiver | [`Intent.ACTION_MY_PACKAGE_REPLACED`](https://developer.android.com/reference/android/content/Intent#ACTION_MY_PACKAGE_REPLACED) |
| Only `tel:` calls are screened; contacts need `READ_CONTACTS`; restricted, unknown, unavailable and payphone presentations are not provided; five-second limit | [`CallScreeningService.onScreenCall`](https://developer.android.com/reference/android/telecom/CallScreeningService#onScreenCall(android.telecom.Call.Details)) |
| Responses to outgoing calls are ignored | [`CallScreeningService.respondToCall`](https://developer.android.com/reference/android/telecom/CallScreeningService#respondToCall(android.telecom.Call.Details,%20android.telecom.CallScreeningService.CallResponse)) |
| Skipping the call log is honoured only for carrier and system screening apps | [`CallResponse.Builder.setSkipCallLog`](https://developer.android.com/reference/android/telecom/CallScreeningService.CallResponse.Builder#setSkipCallLog(boolean)) |
| The screening role requires only a service protected by `BIND_SCREENING_SERVICE` | [`PermissionController/res/xml/roles.xml`](https://android.googlesource.com/platform/packages/modules/Permission/+/refs/heads/main/PermissionController/res/xml/roles.xml) |
| `dpm set-device-owner` enables the administrator before assigning ownership | [`DevicePolicyManagerServiceShellCommand`](https://android.googlesource.com/platform/frameworks/base/+/refs/heads/main/services/devicepolicy/java/com/android/server/devicepolicy/DevicePolicyManagerServiceShellCommand.java) |
| Incoming filtering is skipped for emergency callback mode, emergency SMS mode, network-identified emergency calls and self-managed calls | [`CallsManager.onSuccessfulIncomingCall`](https://android.googlesource.com/platform/packages/services/Telecomm/+/refs/heads/main/src/com/android/server/telecom/CallsManager.java) |
