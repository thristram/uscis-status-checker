# Simulator UI inspection with synthetic data

`USCISUIInspection` is a separate Simulator-only target using the real feature views. Its bundle identifier is `app.uscistracker.uiinspection`. It now constructs a wholly synthetic TST-prefixed case in memory, with an example applicant and artificial dates. It never loads a user-provided JSON file. No real case payload belongs in source, resources, screenshots, review renderers or update bundles.

Select the inspection scheme and a Simulator, then Run. The normal native target excludes the inspection bootstrap. `scripts/check-native-data.py` validates this boundary. Public bulletin reads still use the shared public repository, without USCIS credentials.

The optional `UI_INSPECTION_PAGE` and `UI_INSPECTION_AUTOTOUR` flags review the existing screens. This is visual testing only and does not validate real login, cookie expiry or network integration.

Previous local sample inputs and review artifacts were removed during privacy cleanup. Earlier screenshots/build evidence must not be reused as retained case samples.
