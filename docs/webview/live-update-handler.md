# 📲 Torn PDA - JavaScript Live Update Handlers

## Overview
This document describes how a userscript or web page can show a Live Update from JavaScript: a title, an optional body and a countdown to a target time, with a tap target.

- **Android only.** On other platforms both handlers return an error.
- On Android 16 and later the card is promoted: a chip in the status bar shows the chip text, and the card itself (notification shade and lock screen) shows the title, the body and the countdown. On older Android versions it is a regular notification with the same countdown.
- There is a **single slot** shared by all scripts. Starting a Live Update while another one is showing replaces it.
- Users can silence these cards separately from the travel and racing Live Updates, in the system notification settings of Torn PDA (channel *Script updates*).

If the Live Update cannot be shown, use [`scheduleNotification`](./notification-handlers.md) as a fallback (see [Error cases](#-error-cases)).
<br/><br/>

## Handler #1 - Start Live Update

Shows a Live Update, or updates the one that is already showing.

### 🔹 Usage Example:
```javascript
window.flutter_inappwebview.callHandler('startLiveUpdate', {
  title: 'Chain 250',                          // [required] 1 to 40 characters
  body: 'Timeout',                             // Optional, up to 80 characters
  targetTimestamp: Date.now() + 240000,        // [required] UNIX timestamp in ms, in the future and at most 24 hours ahead. Example: in 4 minutes
  chipText: 'CHAIN',                           // Optional, up to 7 characters (default: local time of the target, HH:mm)
  urlCallback: 'https://www.torn.com/page.php' // Optional, opened inside Torn PDA when the card is tapped (default: Torn home)
}).then(response => {
  if (response.status === 'error') {
    // Fall back to a regular notification
  }
});
```

### Parameters:
| Parameter         | Type    | Required | Description                                                                                          |
|-------------------|---------|----------|------------------------------------------------------------------------------------------------------|
| `title`           | String  | ✅ Yes   | Main text of the card (1 to 40 characters)                                                           |
| `targetTimestamp` | Integer | ✅ Yes   | UNIX timestamp in milliseconds. Must be in the future and at most 24 hours ahead                     |
| `body`            | String  | ❌ No    | Secondary text (up to 80 characters)                                                                 |
| `chipText`        | String  | ❌ No    | Text of the status bar chip (up to 7 characters). Default: local time of the target, as `HH:mm`      |
| `urlCallback`     | String  | ❌ No    | `http` or `https` URL (up to 2048 characters) opened in Torn PDA when the card is tapped. `http` is upgraded to `https` |

📖 Note:
- The countdown runs to `targetTimestamp`, and the card **removes itself at that time**, even if Torn PDA has been closed in the meantime.
- Calling `startLiveUpdate` again replaces the current card. If every argument is identical to the previous call, the card is left alone (no flicker). Note that a `targetTimestamp` computed from `Date.now()` is different on every call.
- The user can dismiss the card at any time.
- The card belongs to Torn PDA, not to the page: it stays up after the page that started it is closed.

### Response:
- **Success:**
  - **status:** `"success"`
  - **message:** `"Live Update started"` or `"Live Update updated"`
  - **data.state:** `"started"` (nothing was showing) or `"updated"` (the current card was replaced or confirmed)
- **Error:**
  - **status:** `"error"`
  - **message:** A description of the error

### 🔸 Error Cases:
- Not running on Android (`Error: Live Updates from scripts are only supported on Android`)
- Missing parameters: `title` or `targetTimestamp`
- `title`, `body` or `chipText` too long, or not a string
- `targetTimestamp` not an integer, in the past, or more than 24 hours ahead
- `urlCallback` not a valid `http` or `https` URL: longer than 2048 characters, without a host that has a dot (such as `localhost`), or with credentials
- The device or the user does not allow it. The message then contains the reason code, for example `Live Update not available: BATTERY_RESTRICTED`. Possible codes are `API_TOO_OLD`, `PERMISSION_DENIED` (notifications disabled), `BATTERY_RESTRICTED` (Torn PDA is subject to battery optimization, as for the travel and racing Live Updates) and `UNKNOWN`

Scripts should treat any error as "no Live Update" and fall back to `scheduleNotification`.


---
<br/><br/>

## Handler #2 - End Live Update

Removes the Live Update that is showing.

### 🔹 Usage Example:
```javascript
window.flutter_inappwebview.callHandler('endLiveUpdate');
```

📖 Note:
- It takes no arguments and can be called at any time: it returns success even if nothing is showing.
- Because the slot is shared, it also removes a card started by another script.

🔸 Error Cases:
- Not running on Android
