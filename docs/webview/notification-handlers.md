# 📲 Torn PDA - JavaScript Notification Handlers

## Overview
This document describes how to use Torn PDA's notification handlers from JavaScript.

Note: refer to this [working example website](https://tornpda.com/developers/notifications-test/) (with Torn PDA) to test these features. Its [source code](https://github.com/Manuito83/torn-pda/blob/master/docs/webview/notification-test-web.md) is also available for easier reference. 
<br/><br/>

## Handler #1 - Schedule Notification

Schedules a notification from JavaScript.

### 🔹 Usage Example:
```javascript
window.flutter_inappwebview.callHandler('scheduleNotification', {
  title: 'Notification title',                // [required]
  subtitle: 'Optional subtitle',
  id: 123,                                    // [required] Beware of existing notification ID (can be checked with another handler)
  timestamp: Date.now() + 60000,              // [required] UNIX timestamp in ms. Example: notification in 1 minute
  overwriteID: false,                         // Overwrite existing notification ID if true (default: false)
  launchNativeToast: true,                    // Shows a toast confirmation (default: true)
  toastMessage: 'Notification scheduled!',    // (default: if empty a custom message will show with date + time)
  toastColor: 'blue',                         // (default: 'blue', but also accepts 'red' and 'green')
  toastDurationSeconds: 4,                    // Duration of the toast on screen (default: 3). The user can click to close.
  urlCallback: 'https://www.torn.com/gym.php', // (default: empty)
  tag: 'my-script'                            // Identifies the owner of the notification, e.g. your script name (default: none). See handlers #7 and #8
});
```
📖 Note: 
- If `launchNativeToast` is true but `toastMessage` is left empty, a default notification message will be show, containing date and local time, such as: *`Notification scheduled for 2025-01-01 12:00:00.000`*
- `tag` is optional. It must be a string of 1 to 32 characters, using only letters, digits, `_`, `.` and `-`. Notifications without a tag behave exactly as before.
- `urlCallback` must be an `http` or `https` URL. `http` is upgraded to `https`.

--

🔸 Error Cases:
- Missing parameters: title, id, or timestamp
- Invalid ID (not between 0-9999)
- Timestamp in the past
- Duplicate ID without overwrite
- Invalid `urlCallback` (not a string, or not an `http` or `https` URL)
- Invalid `tag` (not a string, empty, longer than 32 characters or containing other characters than `A-Z a-z 0-9 _ . -`)


---
<br/><br/>

## Handler #2 - Set Alarm (Android / iOS)

Sets an alarm from JavaScript.

- Android: uses the native alarm intent (as before).
- iOS: uses AlarmKit (available on supported iOS versions). If AlarmKit is not available, the handler returns an error.

### 🔹 Usage Example:
```javascript
window.flutter_inappwebview.callHandler('setAlarm', {
  timestamp: Date.now() + 300000, // [required] UNIX timestamp in ms. Example: 5 minutes from now
  vibrate: true,                  // Enable vibration (default: true)
  sound: true,                    // Alarm sound (default: true)
  message: 'Torn PDA alarm'     // Custom alarm message (default: 'TORN PDA Alarm')
});
```

🔸 Error Cases:
- Alarms require AlarmKit on iOS; if unavailable, an error is returned.
- Missing parameters: id or timestamp.
- Native helper errors (e.g., issues during scheduling) will return an error message.


---
<br/><br/>

## Handler #3 - Set Timer (Android)

Starts a timer on Android from JavaScript.

### 🔹 Usage Example:
```javascript
window.flutter_inappwebview.callHandler('setTimer', {
  seconds: 120,                   // [required] Timer duration in seconds
  message: 'Torn PDA Timer'      // Custom timer message (default: 'TORN PDA Timer')
});
```

🔸 Error Cases:
-	Timers are only supported on Android.
-	Missing required parameter: seconds.
-	Native helper errors (e.g., issues during timer setup) will return an error message.


---
<br/><br/>

## Handler #4 - Cancel Notification

Cancels a scheduled notification.

🔹 Usage Example:

```javascript
window.flutter_inappwebview.callHandler('cancelNotification', {
  id: 123   // [required]
});
```

🔸 Error Cases:
-	Missing parameter id
-	Invalid ID (not between 0-9999)
-	Non-existent notification ID



---
<br/><br/>

## Handler #5 - Get Notification

Checks for an existing notification and retrieves its details.

🔹 Usage Example:

```javascript
window.flutter_inappwebview.callHandler('getNotification', {
  id: 123   // [required] Must be an integer between 0 and 9999
}).then(response => {
  // Process the response here
});
```

### Response Details

- **Success Response:**
  - **status:** `"success"`
  - **message:** A message indicating that the notification was found.
  - **data:** An object containing:
    - **id:** Notification ID.
    - **timestamp:** Scheduled time for the notification (Unix timestamp in milliseconds).
    - **title:** Notification title.
    - **body:** Notification body.
    - **tag:** The `tag` it was scheduled with, or `null` if it has none.
    - **urlCallback:** The `urlCallback` it was scheduled with, or `null` if it has none.

- **Error Response:**
  - **status:** `"error"`
  - **message:** A description of the error, such as:
    - Missing parameter `id`
    - Invalid `id` (must be between 0 and 9999)
    - Notification does not exist

### Web Example

Below is a valid example of how to use the **getNotification** handler:

```javascript
window.flutter_inappwebview.callHandler('getNotification', params)
  .then(response => {
    if (response.status === 'error') {
      console.error(`Error getting notification: ${response.message}`);
      showToast(`No notification found with ID ${id}`, 'warning');
    } else {
      const notif = response.data;
      const notifTime = new Date(notif.timestamp).toLocaleString();
      console.log(`Notification found: ${response.message}`);
      console.log(`Scheduled for: ${notifTime}`);
      showToast(`Notification #${id} found: ${notifTime}`, 'success');
    }
  })
  .catch(e => {
    console.error(`Error checking notification: ${e}`);
    showToast(`Error: ${e}`, 'error');
  });
```

🔸 Error Cases:
-	Missing parameter id
-	Invalid ID (not between 0-9999)
-	Notification doesn’t exist

---
<br/><br/>

## Handler #6 - Get Platform

Returns the current platform the app is running on.

🔹 Usage Example:

```javascript
window.flutter_inappwebview.callHandler('getPlatform').then(response => {
  console.log(`Current platform: ${response.platform}`);
});
```

🔸 Possible Results:
-	Android
-	iOS
-	Windows
-	Unknown

---
<br/><br/>

## Handler #7 - Get Notifications

Lists the pending notifications that were scheduled from JavaScript, optionally only those with a given `tag`.

🔹 Usage Example:

```javascript
window.flutter_inappwebview.callHandler('getNotifications', {
  tag: 'my-script'   // Optional. Without it, all pending JavaScript notifications are returned
}).then(response => {
  // Process the response here
});
```

### Response Details

- **Success Response:**
  - **status:** `"success"`
  - **message:** A message with the number of notifications found.
  - **data:** An array sorted by timestamp (oldest first), empty if there are none. Each item contains:
    - **id:** Notification ID (the one used in `scheduleNotification`).
    - **timestamp:** Scheduled time for the notification (Unix timestamp in milliseconds).
    - **title:** Notification title.
    - **body:** Notification body.
    - **tag:** The notification tag, or `null` if it has none.
    - **urlCallback:** The notification URL callback, or `null` if it has none.

- **Error Response:**
  - **status:** `"error"`
  - **message:** A description of the error, such as an invalid `tag`.

🔸 Error Cases:
-	Parameters must be passed as an object
-	Invalid `tag` (see handler #1 for the allowed format)

---
<br/><br/>

## Handler #8 - Cancel Notifications

Cancels every pending notification scheduled from JavaScript with the given `tag`. There is no cancel-all: cancelling is always scoped to one tag, so use a tag that is unique to your script.

🔹 Usage Example:

```javascript
window.flutter_inappwebview.callHandler('cancelNotifications', {
  tag: 'my-script'   // [required]
}).then(response => {
  if (response.status === 'success') {
    console.log(`Cancelled: ${response.data.cancelled}`);
  }
});
```

### Response Details

- **Success Response:**
  - **status:** `"success"`
  - **message:** A message with the number of notifications cancelled.
  - **data:** An object containing:
    - **cancelled:** Number of notifications cancelled (`0` if none matched).

- **Error Response:**
  - **status:** `"error"`
  - **message:** A description of the error.

🔸 Error Cases:
-	Parameters must be passed as an object
-	Missing `tag`
-	Invalid `tag` (see handler #1 for the allowed format)

---
---
<br></br>
📌 Notes
-	Ensure timestamps are always future-based Unix epoch in milliseconds.
-	Internally (in case you are reviewing the Flutter code), in order to avoid clashes with other notifications, notification IDs requested from JS are prefixed with 88. For example, ID 123 becomes 88123. You don't need to worry about this from a scripting perspective.