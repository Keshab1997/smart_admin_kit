# AGENTS.md — `smart_admin_kit`

Reusable Flutter companion package (`Keshab1997/smart_admin_kit`). Keep business logic decoupled from Material 3 widgets so host apps can either use the built-in EN/বাংলা widgets or build custom UIs on top of the controller/engine. The admin gate must stay fail-closed: taps and PIN alone never grant entry without a backend-confirmed moderator+ role.

- Fast gate: `python3 tool/preflight.py`
- Full check: `flutter analyze --fatal-infos && flutter test`
