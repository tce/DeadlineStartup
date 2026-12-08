# Deadline Startup for iPhone and iPad

Requires iOS or iPadOS 17 or later. Open the repository’s `DeadlineStartup-iOS.xcodeproj`
in Xcode and run the **Deadline Startup** scheme. For a physical device, select your
team under Signing & Capabilities and use a bundle identifier available to your team.

## Open your Mac deadlines

On an iPhone or iPad signed into the same Apple Account, enable iCloud Drive. In the app,
choose **Options → Link iCloud Drive Folder**, then select the `DeadlineStartup` folder
containing `deadlines.json`. The mobile app opens the existing file in place. Deadlines
created in **On this device** mode stay in that separate file when you link the shared folder.

The app refreshes when it becomes active or when you pull down on the list. If a save conflicts
with a change to the file, refresh and reapply the edit. Use **Include Past & Completed** to
find completed entries, and swipe a row to complete, reopen, or delete it.

**Turn On Reminders** schedules local notifications for 9 a.m. on date-only deadlines and one
hour before deadlines with a specific time. Reminders are rebuilt from the latest file the app
has loaded. Open the app after editing deadlines on another device to refresh the schedule.

## Deadline calendar and Lock Screen

The deadline list starts with a twelve-month calendar. A black-and-white checkerboard marks a deadline and
a solid green square marks a day with a saved writing session longer than one minute, including
days that also have a deadline. Use the arrows to browse earlier writing days, and tap a day to see its deadlines.
Link your Mac’s shared folder to see the writing sessions recorded there.

Run the updated app on the iPad and open it once. Touch and hold the Lock Screen, choose
**Customize → Lock Screen**, then add **Deadline Startup → Deadline Calendar** in the widget
area. The widget shows a grid with one column per week and the next deadline date underneath. Its checkerboard and solid square work in
the Lock Screen’s monochrome mode. Tap the widget to open the full calendar. Open the app to
refresh the widget’s data after making changes on your Mac.

The app and widget must use the same signing team and App Group. Xcode is configured to
register the group automatically. If you need a different bundle identifier, edit
`DEADLINE_BUNDLE_IDENTIFIER` under the **project’s Build Settings** so the app, widget,
and related App Group all use the same base identifier.
