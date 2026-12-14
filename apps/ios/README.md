# Native iOS application

Open `USCISTracker.xcodeproj` with Xcode 26+ (generated using the installed Xcode 27.2 SDK). Deployment target: iOS 26. Source is under `USCISTracker/`, grouped into App, Domain, Infrastructure, Features and Resources.

From the repository root run `sh scripts/check-ios.sh` and `sh scripts/build-ios.sh`. Regenerate the project with `python3 scripts/generate-ios-project.py` when adding files. No third-party Xcode project generator is required.

Read `../../docs/IOS-IMPLEMENTATION.md` for implemented behavior, build restrictions and outstanding features. There is no bundled bulletin; public data comes from R2 or approved live GitHub upstream and the UI identifies its actual source; USCIS WebKit/API integration requires device testing. The R2 client is implemented; initial public data publication is still required. See `../../docs/UI-REPAIR-AND-CLOUD.md`. The CaseWidgets WidgetKit extension is embedded by the main target. Add and configure it through the system widget gallery. The app and extension require the group.app.uscistracker.shared App Group entitlement on a physical device.

See `../../docs/LIVE-DATA-AND-LOGIN.md` for confirmed-account migration and actual data sources.

For login-free visual checks using an explicitly supplied response, use the separate Simulator-only USCISUIInspection scheme. See [UI inspection](../../docs/UI-INSPECTION.md). Normal Debug/Release builds do not include its sample or bootstrap.
