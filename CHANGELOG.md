# v3.3.0 - 2027/01/01 (All Platforms)

## Features

- Update to Buttplug 13.0.2 / Intiface Engine 6.0.2 / Device Config 13.0.2 (`rust_lib_intiface_central` 2.2.0)
  - Updates btleplug to 0.13.7
  - Adds support for engine handshake timeout configuration
- Add "Start Minimized" option for desktop platforms (#110)
- Show client connecting status in the control UI while a client handshake is in progress (#309)
- Rewrite settings screens using native `material_ui` widgets instead of `flutter_settings_ui` (#311)
  - Improves header hierarchy and label readability on narrow screens
- Migrate desktop window, screen, and tray management (`tray_manager`, `window_manager`, `screen_retriever`) to `nativeapi`
- Migrate iOS app lifecycle to `UISceneDelegate` and `FlutterImplicitEngineDelegate` (#243)
- Remove CocoaPods on macOS and iOS, using Swift Package Manager and static Rust linking

## Bugfixes

- Keep the main window accessible if tray setup or startup initialization fails
- Show an error screen with a reload action when app initialization fails (#281)
- Remember maximized window state when restoring window position (#303) and fix window bounds checks (#189)
- Reload device configuration automatically after downloading updated device configs (#300)
- Respect crash reporting consent in both Dart and Rust while keeping manual log submission available, and rate-limit repeated Sentry events
- Block blank log submissions and log/display Sentry event IDs after submitting logs (#105, #138)
- Improve log viewer usability and scrolling stability (#52, #288)
- Handle engine stop requests during startup and surface shutdown failures properly
- Fix device output command error handling, out-of-order completion reconciliation, and range slider edits (#282)
- Round slider floating-point drift and show connection status on the device detail page (#192, #266)
- Read the actual input sensor type instead of always requesting battery (#301)
- Prefer device display name in Discord Rich Presence (#164)
- Remove unused `showNotifications` configuration preference (#283)

# v3.2.2 - 2026/10/05 (All Platforms)

## Features

- Smoothed device output observation charts
  - Charts now scroll in real time based on when samples were received, instead of only moving when new device events arrive
  - Signed outputs like rotation now chart from -100% to 100% instead of clamping to zero
  - Device detail chart now has percentage and time axes, grid lines, and a current value marker

## Bugfixes

- Keep chart history aligned to the 10 second window when device timers run faster than nominal
- Update to Buttplug 12.0.2 / Intiface Engine 5.0.5
  - Updates btleplug to 0.13.4

# v3.2.1 - 2026/09/27 (All Platforms)

## Bugfixes

- Fix Tray Manager crash on windows
  - Rolled back to v0.5.3 to avoid cnativeapi crash
- Update to btleplug 0.13.3
  - Contains several small fixes, but also cleans up double free in Android that was #1 crash
- Restore < 3.2.0 XInput configurations
  - So our new config using SDL doesn't break everyone that hasn't updated yet
- Update to latest Buttplug
  - Tons of small bug fixes

# v3.2.0 - 2026/09/20 (All Platforms)

## Features

- Added SDL Gamepad Support
  - Allows gamepad rumble control on win/mac/linux
  - Removed XInput and Joycon HW Managers
- Updated Serial Dialog
  - Sucks less now
- Raised minimum macOS version to 12.0
  - Required by the updated Sentry SDK; macOS 11 is no longer supported

## Bugfixes

- Fix macOS, iOS, and Android builds failing to compile after dependency updates (tray_manager 0.7 API change, flutter_foreground_task 11 iOS module layout, flutter_rust_bridge Dart/Rust version skew)
- Fix engine startup failing with a Flutter/Rust bridge version mismatch by aligning the bridge to 2.13.0 across Dart, Rust, and codegen

# v3.1.1 - 2026/08/02 (All Platforms)

## Features

- Update to Buttplug v11.0.0/Intiface Engine v4.1.0/Device Config v11.0.0

## Bugfixes

- Fix device outputs settling on a stale value, caused by output commands being debounced
- Fix engine shutdown hanging or reporting the wrong result when running in the foreground service
- Fix nondeterministic shutdown of the embedded engine runtime
- Fix macOS builds missing CocoaPods plugin integration
- Fix Android APK builds shipping without the Rust native library, crashing on startup when sideloaded
- Fix Android crashing instantly on ChromeOS and x86_64 devices, which advertised x86_64 support without shipping the libraries for it
- Fix serial devices failing to open on macOS with "Operation not permitted", including TCode devices and Lovense serial dongles
- Fix a Bluetooth error flood being able to stall the engine and stop device commands from being sent
- Fix engine start failures other than a port collision producing no error message or dialog
- Fix the log display buffer growing without bound, consuming gigabytes over long sessions with chatty clients
- Fix log files growing large enough to break Sentry attachment uploads, capping them at 10MB
- Fix the Windows installer showing a placeholder version instead of the real one

# v3.1.0 - 2026/06/01 (All Platforms)

## Features

- Add redesigned device list and detail screens
  - Connected device controls now live inside the Devices tab
  - Device information, configuration, and feature settings now use internal page navigation
- Add per-feature output observation charts and device list sparklines
- Add simulated device management UI and engine setting
- Add two-page device addition wizard
- Add mobile mDNS platform integration
- Update to Buttplug v10.0.4/Intiface Engine v4.0.4/Device Config v10.1.1
- Add device support
  - Adorime Anal Vibrator 2
  - Bestvibe Rotational Vibration
  - Honey Play Box Frenzy
  - Honey Play Box Noah
  - JoyHub Aurora II, Mystor, Phantom, Pixel, Rose Star, Sync Flare, Thelma, Vortus, and Vows
  - Lelo Boomerang
  - Luvmazer Fantasy Nova
  - Luvmazer Rose Finger Vibe
  - WeVibe Jive Lite

## Bugfixes

- Fix HwPositionWithDuration configuration rendering in feature cards
- Show a warning when the engine port is already in use
- Handle Discord IPC failures without disrupting startup
- Fix GUI settings emissions after close
- Add new JoyHub Rosella 2 and Svakom Pulse Lite Neo identifiers
- Add heater support to JoyHub Thermos

# v3.0.4 - 2026/04/01 (All Platforms)

## Features

- Device Support
  - TryFun
  - MyMuse Plus
  - Various Joyhub Devices

## Bugfixes

- Fix issues with devices not being rediscovered after disconnect
- Fix issues with DeviceList messages having incorrect message IDs

# v3.0.3 - 2026/03/14 (All Platforms)

## Features

- Add deprecation notice for Lovense Connect and Lovense Dongle

## Bugfixes

- Remove icon tray on linux
  - Too much platform variation, requires libraries a bunch of people don't have
- Fix issues with foreground startup races on mobile
  - Should make start/stop server on Android not lock up as often, if at all
- Update to Buttplug w/ btleplug 0.12
  - Should fix several Android crashes

# v3.0.2 - 2026/02/08 (iOS only)

## Bugfixes

- Fixed issue with bluetooth permissions checks not working on iOS
- Fixed issues with not being able to test iOS builds locally

# v3.0.1 - 2026/02/07 (All Platforms)

## Features

- (Desktop Only) Added tray icon, with options to turn off or only have tray icon on supported platforms
- Add option to reverse output on Position/PositionWithDuration features
- Add option to set message gap on user device configs

## Bugfixes

- Fixed display of app version and config file version in setting screen
  - Broke on new settings widget upgrade in v3
- (Mobile Only) Made "Help & About" navigation button on settings screen actually be a button
  - I wonder how many people knew you could click on that.
- Replace std::sync mutexes with parking_lot
  - Should fix some crashes on Android
- Fix double-init of rust logging causing silent background crashes
  - Once again, mostly for Android
- Add bluetooth permissions and status checks, engine now doesn't run if bluetooth isn't on
  - Guess what: Android! This is actually our biggest crash there
- Make "Send Logs To Developers" button actually work again
  - Broke on new settings widget upgrade in v3
- Make "Send Logs To Developers" not resend logs on every repaint
  - Which explains why I was getting 10s of logs in and seeing spike warnings on sentry

# v3.0.0 - 2026/01/31 (All Platforms)

## Features

- Update to Buttplug v10/Intiface Engine v4! It's done! 3.5 years of work, done!
- New device support since Beta 4
  - KGoal Boost
  - Adorime Cockring
  - Luvmazer Dildo
  - Add Temp/LED to Joyhub devices
  - Lovense Lush Anal
  - Svakom protocol fixes
  - Joyhub Dodge
- Not much noticable in Central otherwise, because all of the work has been concentrated on
  Buttplug. Now it's time to start working on this.

# v3.0.0 Beta 4 - 2025/12/29 (Desktop Platforms)

## Bugfixes

- Clean up message formatting for Inputs

# v3.0.0 Beta 3 - 2025/12/28 (Desktop Platforms)

## Features

  - Update to Buttplug v10.0.0b3/intiface Engine v4.0.0b3
    - Tons of new device support
      - The Handy 2 Pro
      - The Oh!
      - Adorime Pink Touch
      - WeVibe Sync O
      - JoyHub Torque
      - JoyHub Mighty
      - JoyHub Violet Gale
      - Vorze Omorfi
      - Sensee Markel
      - Easylive Gamer
      - New(?) Nobra Controllers
      - Fluffer devices (new MotorBunnys)
      - Adorime Cock Ring
    - Finished implementing v4 spec, now used in Central for Devices panel
    - Lots of bugfixes
  - Update all dependencies to latest
  - Move to using buttplug_dart v1b1 (v4 spec)

## Bugfixes

- Fix issue with using hot restarts during dev
- Fix issue with macOS often showing blank screens
- Fix engine stop never completing on macOS
- Fix order of engine stop messages that were racing

# v3.0.0 Beta 2 - 2025/10/18 (Desktop Platforms)

## Features

- Add REST API Mode Selection UI
  - Allows using the buttplug server as a REST server instead of a websocket server
- Update for Heater -> Temperature output type change in Buttplug v10

## Bugfixes

- Remove Raw Message settings
  - Feature was removed in Buttplug v10, with no backward compat
- Handle version inclusion and checking for prerelease correctly
  - package_info_plus doesn't know how to deal with -beta, so just load the string from pubspec.

# v3.0.0 Beta 1 - 2025/10/12 (Desktop Platforms)

## Features

- Update to Buttplug v10.0.0b1/Intiface Engine v4.0.0b1
  - Introduce new v4 message spec (SUBJECT TO CHANGE WHILE IN BETA)
  - Massive rewrite of like half the library cause I spent 3 years fucking around lol
  - Tons of device updates
- Move to flutter_rust_bridge v2
  - Generally cleaner rust bindings
  - Still a ton of boilerplate
- Added Prelease version toggle.

## Bugfixes

- Central now warns if device files are corrupt, versus just stalling

# v2.6.8 - 2025/09/13 (All Platforms)

## Features

- Update to Buttplug v9.0.9/Intiface Engine v3.0.9
  - Support for a bunch of new devices

# v2.6.7 - 2025/04/25 (All Platforms)

## Features

- Update to Buttplug v9.0.8/Intiface Engine v3.0.8
  - Support for a bunch of new devices
  - Bugfixes for serial port devices, device limits

# v2.6.6 - 2025/02/08 (All Platforms)

## Features

- Update to Buttplug v9.0.7/Intiface Engine v3.0.7
  - Support for a bunch of new devices
  - Renamed lovense devices should still connect now

## Bugfixes

- Use a different about tab text for Android so we don't get taken off the store for payment link
  violations.

# v2.6.5 - 2024/12/25 (All Platforms)

## Features

- Update to Buttplug v9.0.6/Intiface Engine v3.0.6
  - Support for 35 new devices, including Lovense Osci 3/Gush 2 support and Kiiroo ProWand (and like
    15 new joyhub toys. lol.)
- Discord Rich Presence Capabilities
  - OFF BY DEFAULT, Desktop Intiface Central only
  - Allows discord to show status of intiface central and connected hardware on the user's bio

## Bugfixes

- Fix state addressing in Scalar/Rotate devices
- Various protocol fixes
- XInput/Joycon options no longer show up on Linux/macOS (as they only work on Windows)
- Device config now loads properly even if user config doesn't exist

# v2.6.4 - 2024/10/06 (All Platforms)

## Features

- Update to Buttplug v9.0.4/Intiface Engine v3.0.4
   - Lovense Solace Pro linear movement support
   - Lovense Solace stop fix
   - Many device updates

# v2.6.3 - 2024/09/29 (Android Only)

## Bugfixes

- Remove about page message linking to Patreon, due to Google Play Store restrictions

# v2.6.2 - 2024/09/02 (All Platforms)

## Features

- Update Android to adaptive icon (Thanks t895!)
  - Actually came out in v2.6.1 but I forgot to tag it there.

## Bugfixes

- Fix permissions issues with Foreground Task on Android 14
- Fix issue with message ids not being set in upgrade/downgrade cases (Fix in Buttplug v9.0.1)

# v2.6.1 - 2024/09/01 (All Platforms)

## Features

- Update to Buttplug v9/Intiface Engine v3.0.1
  - Mostly internal changes, but a lot of them (including a complete rewrite of our message
    downgrade system and starting developing on our new message spec version)
  - 3 months worth of device updates, including Lovense Mini Sex Machine, tons of galaku/joyhub
    devices, etc.

## Bugfixes

- Repeater will now automatically prefix protocols with "ws://" if user does not.
- "Index is 1 but array size is 1" error should be resolved

# v2.6.0 - 2024/05/15 (All Platforms)

## Features

- Update to Buttplug v8/Intiface Engine v3
  - Completely overhauls configuration system
  - User configurations should no longer be removed, even if they don't show up in the UI yet
  - Opens up development of many new features (included simulated devices, hopefully coming in
    v2.6.1)
  - As usual, a bunch of device support additions also
- Serial Port devices can now be added via the GUI
- Device actuator maximum/minimum can now be set in Devices Panel

# v2.5.7 - 2024/04/20 (All Platforms)

## Features

- Massive number of device support updates, including JoyHub, Kiiroo, and Lioness. See
  https://github.com/buttplugio/buttplug/blob/buttplug-7.1.15/buttplug/CHANGELOG.md for full list.

## Bugfixes

- Fix issue with Lovense Solace running > v30 firmware
- Fix issues with Motorbunny, Joyhub devices

# v2.5.6 - 2024/03/16 (All Platforms)

## Features

- Repeater Mode (Experimental, Opt-In via Settings)
  - Acts as a simple websocket proxy, allowing bouncing to Buttplug Client/Server connections to
    Mobile/Desktop
- WINDOWS ONLY - Autoupdate Mechanism
  - When update is available, Intiface Central can download and run installer instead of the user
    having to go through the browser.
- Massive number of device support updates, see https://github.com/buttplugio/buttplug/blob/buttplug-7.1.14/buttplug/CHANGELOG.md for full list.

## Bugfixes

- Fix links in markdown documents on Android (#125)

# v2.5.5 - 2024/01/28 (All Platforms)

## Features

- Update to Buttplug v7.1.13/Intiface Engine v2.0.1
  - More accurate/complete logging
  - Move crash reporting to layer where we can see errors in rust bridge
  - Massive number of device support updates, see https://github.com/buttplugio/buttplug/blob/buttplug-7.1.12/buttplug/CHANGELOG.md for full list.
- Added option to turn off window position setting on startup

# v2.5.4 - 2023/11/18 (Android)

## Bugfixes

- Update to Buttplug v7.1.10
  - Bluetooth name parsing fix for Lovense Solace on Android

# v2.5.3 - 2023/11/16 (All Platforms)

## Features

- Update to Buttplug v7.1.9
  - Add support for Lovense Solace, OhMiBod Foxy, Chill

# v2.5.2 - 2023/11/05 (Mobile Platforms)

## Bugfixes

- Fix bug where native API was not initialized on creation of new foreground service (#111)

# v2.5.1 - 2023/11/04 (All Platforms)

## Features

- Added Device Support (via Buttplug v7.1.8)
  - Lovense Lapis, Vulse
  - Funtown toys

## Bugfixes

- Fixed Svakom Sam Neo connection issue
- Fixed Synchro connection issue
- Fixed monitor bounds check for multiple monitor support
- Moved dylib loading to after crash reporting setup, so we can hopefully get better crash stacks
- Fixed issue with lovense connect spamming logs
- Fixed issue with common Buttplug events in buttplug_dart causing log warnings (and therefore
  reporting to sentry)

# v2.5.0 - 2023/10/19 (All Platforms)

## Features

- iOS Backgrounding now stable, defaulted to on
- Crash Reporting and Log Submission moved to main settings

## Bugfixes

- Fixed issue where app window can disappear in multi-monitor situations on desktop
- Fixed issue with server shutdown instability on android
- Device Settings UX now expands correctly
- Fixed memory leak when mDNS system on
- Fixed icons on iOS
- Application display name on macOS, Android should now be "Intiface Central"
- Trying to delete non-existent config files will no longer freeze app load
- Desktop-only device managers no longer show up in mobile advanced settings

# v2.4.5 - 2023/10/08 (Desktop Platforms)

## Bugfixes

- Update to Buttplug v7.1.6/Engine v1.4.5
  - Fixes issues with Lovense Dongles

# v2.4.4 - 2023/10/04 (All Platforms)

## Features

- Update to Buttplug v7.1.5/Intiface Engine v1.4.3
  - See [Buttplug Changelog](https://github.com/buttplugio/buttplug/blob/master/buttplug/CHANGELOG. md) for full info
- Added HID Manager for supporting Joycon connections
- (EXPERIMENTAL) Added Crash Reporting (opt-in, off by default)
- (EXPERIMENTAL) Added mDNS broadcast capabilities for engine
- (EXPERIMENTAL) Added manual log submission capabilities

# v2.4.3 - 2023/07/22 (All Platforms)

## Features

- Intiface Central now generates from CI builds

## Bugfixes

- Fix freeze on boot for macOS
- Move linux build image from Ubuntu 20.04 to Ubuntu 22.04
  - Should fix library compat issues on modern linux distros
- Fix device tab page going blank on first device connect
- Fix device title not showing in disconnected devices on first device connect

# v2.4.2 - 2023/07/16 (All Platforms)

## Features

- Update to Buttplug v7.1.2/Intiface Engine v1.4.2
  - Mostly device additions, maybe some bluetooth bug fixes, lovense connect fixes
  - See [Buttplug Changelog](https://github.com/buttplugio/buttplug/blob/master/buttplug/CHANGELOG.md) for full info
- Websocket Device setup now has UI
- Created Advanced Settings section
  - Adds raw message settings
  - Moved less-used device managers to advanced

## Bugfixes

- Devices with Raw Message exposure no longer throw errors
- Invalid configurations now deleted on startup, versus stalling app load
- Vague icons now have wording in control panel
- Changes from No symbol to Sleep symbol when engine not running
- Fixed control widget layout to not linebreak on mobile
- Added ws:// prefix for server address
- "Listen on All Interfaces" on desktop now shows 0.0.0.0 instead of null in control panel

# v2.4.1 - 2023/06/10 (iOS)

## Bugfixes

- Only query for android info on android (freezes other platforms)

# v2.4.0 - 2023/05/21 (All Platforms)

## Features

- Upgrade to Flutter v3.10
  - There's more material components, so who knows what UI might've changed.
- User Device Configuation
  - List all known (previously connected to) devices even when server not up
  - Device indexes now saved between sessions
  - Ability to add a "display name" to a device
  - Ability to choose whether or not to connect to a device
- Added Start Server on Startup Options
- Desktop - Window now remembers size, position on desktop
- Collapsable mode removed for now
  - Causes tons of issues on linux, doesn't resize right, etc...
  - Will come back in another version
- Android now defaults to foreground task mode
  - Can still opt-out on settings, but not recommended
- Update to Buttplug v7.1.0
  - Tons of device protocol fixes/updates

## Bugfixes

- Simplified internal configuration system
- Fixed bug where engine messages may possibly be repeated on engine restart

# v2.3.1 - 2023/04/14 (Android)

## Features

- Builds now include binaries for 32/64-bit ARM CPUs
- Removes background scanning perm on Android
  - Should allow app to pass review, but will break scanning in background for now.

# v2.3.0 - 2023/02/19 (All Platforms)

## Features

- Update to Flutter v3.7
  - I guess we're changing colors now too since that changed the main theme color.
- Update to Intiface Engine v1.3.0/Buttplug v7.0.2
  - Fixes bug with unordered shutdown causing engine hangs
  - Addition of Websocket Client Connector for Engine (no UI in Engine for this yet)
  - Hardware support updates for Kizuna, Svakom, Sakuraneko products
- Add option for using foregrounding (Android only)

## Bugfixes

- Actually release the correct Linux version of the app this time. :|

# v2.2.2 - 2023/01/16 (All platforms)

## Features

- Update to Intiface Engine v1.2.1/Buttplug v7.0.1
  - Mostly hardware protocol updates and bug fixes, see Buttplug v7.0.1 CHANGELOG for more info.

# v2.2.1 - 2023/01/05 (iOS)

## Bugfixes

- Fixed iOS symbol stripping being too overzealous and stripping rust symbols.
- Fixed Version updater showing updates available for Mobile builds.

# v2.2.0 - 2023/01/02 (Desktop)

## Features

- Update to Intifice Engine 1.2.0/Buttplug v7.0.0
  - Added Device Support
    - GBalls v3
    - The Cowgirl/The Unicorn
  - Bugfixes for user config loading
  - Bugfixes for Svakom Iker

# v2.1.0 - 2022/12/19 (Desktop)

## Features

- Update to Intiface Engine 1.1.0/Buttplug v6.3.0
  - Added Device Support
    - MetaXSire (all products)
    - Lovense Gemini, Gravity, Flexer
    - Roselex (all products)
    - Hismith Widolo devices
    - TryFun Yuan series devices
  - Add support for the Kiiroo Pearl 2.1 Sensors and Battery Level

## Bugfixes

- Buttplug v6.3.0 bugfixes
  - Buttplug #532: Simplify Generic Command Manager Match-all Processing
    - Fixes issues with Satisfyer/WeVibe/Magic Motion for applications with high thruput
  - Fix issues with Lovense vibration command formation between single/multi vibrator devices
  - Fix issue with the Vorze Cyclone SA not being addressed correctly
  - Fix Hgod protocol update loop
  - Fix deserialization of multi-type battery field in Lovense Connect service

# v2 - 2022/11/26 (Desktop/iOS)

## Bugfixes

- Remove some spammy log messages
- Update to Buttplug v6.2.2
  - Server should run StopAllDevices before exiting
  - Fix issues with only Bluetooth DCMs working
  - Fix issues with XInput devices panicking
  - Fix issues with Lovense Dongle devices panicking
  - Fix error message that's not actually an error on iOS/macOS

# v1 - 2022/11/24 (All Platforms) 

## Features

- Added basic help/about panel content
- Updated to Intiface Engine v1.0.4
  - Includes Buttplug v6.2.1, w/ Lovense Flexer support, Lovense Connect fixes

## Bugfixes

- Fixed device panel scrolling on mobile
- Removed "Start Server on Startup" option until we've shipped a few versions and have a fallback
  for the server possibly crashing on startup.

# v0.0.4 - 2022/11/15 (Desktop/Android)

## Features

- Device panel implementation
  - Can connect to and test device movements.
  - Allows for reading of sensors (subscribing coming later)
  - Can be used while clients are connected, or if clients are not connected.

## Bugfixes

- Fixed Lovense Connect settings
- Fixed Android App Permissions
- Default to expanded UI on Desktop

# 0.0.3 - 2022/11/06 (Desktop)

## Features

- Device Panel has beginnings of device controls
- Re-enable macOS Sandbox
- Add link handling in news display
- Log to files (limited to last 5 sessions)
- App reset works completely within the app (needed for iOS)
- Error notifications now show up in icon color and compact display
- App splash screen

## Bugfixes

- Links now clickable in News panel
- macOS has sandbox activated again
- Add guard to make sure multiple servers can't run at once
- Reset server on start when in Debug (for GUI reloading)
- Consolidate bridge tasks but make sure they don't stall

# 0.0.2 - 2022/10/23 (Desktop)

## Features

- Update to Intiface engine v1.0.2/Buttplug v6.1.0
  - Adds new Bluetooth device finding methods
  - Fixes Keon naming
  - Fixes issues with Buttplug servers not connecting to older clients
- Engine is now built into Intiface Central.
  - Good news: Less external engine breakage and weird OS security issues. Bad news: Gotta update
    app any time Buttplug updates.
- Ability to set Websocket server port.

## Bugfixes

- Fixed issue with Android dead code elimination removing btleplug symbols in release
- Settings changes now only allowed when server not running

# 0.0.1 - 2022/10/15 (Desktop)

## Features

- Add check for Intiface Central Desktop updates
- Removed control panel status icons, now only display when status is live (i.e. update waiting)
- Added ability to reset configuration
- Update check now happens on start automatically, with option to disable

## Bugfixes

- Start/Stop server button now actually looks like a button
- Intiface Central Desktop now checks for engine existence, warns if it doesn't exist

# 0.0.0 - 2022/10/02 (Desktop/Android)

## Features

- First released version, discord distribution only
- Basic server start/stop, hosting on websockets on desktop/mobile
- Can download news and engine updates
- Simple settings panel
- Device panel shows currently connected devices
