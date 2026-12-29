# Free Sleep Tracker

I do not want to pay for a sleep tracking app, so I made one. It is a small iPhone app with no account, ads, subscription or server. Feel free to clone and use it.

![The Tonight, History and night detail screens, with made-up data](screenshots.png)

- **Tonight:** set an alarm, tap **Start sleep** and lock your phone.
- **Smart alarm:** rings up to 30 minutes early if you are already stirring.
- **Morning summary:** estimated sleep, times awake, snoring and how you feel.
- **History:** your last 7 days against your goal, and every past night.
- **Private:** nights stay on your phone. Sound is checked for snoring and never recorded. You can export a CSV.

## Install it on your iPhone

You need a Mac with Xcode 16 or later, an iPhone with iOS 17 or later, and a free Apple ID.

1. Clone this repository and open `SleepTracker.xcodeproj`.
2. In Xcode, open **Settings > Accounts** and add your Apple ID.
3. Select the **SleepTracker** target, open **Signing & Capabilities** and pick your personal team. If Xcode says the bundle identifier is taken, change it to something unique.
4. Connect your iPhone, select it at the top of the window and press **Run**.
5. If the iPhone asks, turn on **Settings > Privacy & Security > Developer Mode**. Then trust your Apple ID in **Settings > General > VPN & Device Management**.

With a free Apple ID, the app stops opening after 7 days. Press **Run** again to renew it. Your nights are kept as long as you do not delete the app.

## Use it at night

- Put the phone on the mattress near your pillow, and plug it in. Do not cover it, because it can get warm.
- Allow the microphone. iOS suspends the app on a locked phone without it.
- Turn the volume up. The alarm uses the media volume.
- Do not swipe the app closed.
- Set a second alarm in the Clock app until you trust this one.

## What it can and cannot tell you

The app counts seconds of movement in each minute and estimates whether you were awake, restless or still. A phone cannot measure REM or deep sleep, so the app does not show them. Lying still while awake can count as sleep, and a partner or pet can add movement. If there is too little data, you see your time in bed and no estimate. This is not a medical device.

If still nights look restless, or restless nights look still, change `threshold` in `SleepTracker/Tracking/MotionSensor.swift`.

## Code

| Folder | What it does |
| --- | --- |
| `SleepTracker/Model` | Nights, the sleep estimate, the alarm rule and storage |
| `SleepTracker/Tracking` | The sensors, the alarm sound and the running night |
| `SleepTracker/Views` | The SwiftUI screens |

It uses only Apple frameworks. Run the tests in Xcode with **Command-U**.
