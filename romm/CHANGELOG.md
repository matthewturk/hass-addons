<!-- https://developers.home-assistant.io/docs/add-ons/presentation#keeping-a-changelog -->

## 1.11.7

- Fix ROM downloads and resource serving by configuring RomM's base path before
  nginx configuration is rendered.

## 1.11.6

- Run Home Assistant configuration once at startup rather than repeatedly
  restarting it as a supervised service.

## 1.11.5

- Apply declared add-on defaults to options missing from older configurations,
  preventing literal `null` values from reaching RomM and Gunicorn.

## 1.11.4

- Treat an absent OIDC authorization parameters option as empty instead of
  passing `null` to RomM, which prevented database migrations from starting.
- Report invalid OIDC authorization parameters before starting RomM.

## 1.11.3

- Persist all configured RomM environment variables in s6's shared container
  environment so supervised services receive database, authentication,
  metadata-provider, and SMTP credentials.

## 1.11.2

- Replaced the add-on entrypoint wrapper with RomM 5.5's standard s6
  `cont-init` lifecycle.
- Home Assistant database and authentication options are loaded into s6's
  container environment before RomM migrations start.

## 1.11.1

- Fixed startup on RomM 5.5: removed the separately installed s6-overlay and
  stopped preserving/executing `/init` as a child process.
- The add-on now applies Home Assistant configuration first, then hands control
  to RomM's official entrypoint and keeps its bundled s6-overlay at PID 1.

## 1.11.0

- Updated RomM to `5.5.2`, the latest stable release.
- Added 5.5 configuration for the database port, public base URL, kiosk mode,
  timezone, secure session cookies, and OIDC authorization parameters.
- Updated Demozoo configuration to use `demozoo_api_key` (RomM 5.5 no longer
  reads `demozoo_api_enabled`) and exposed the Steam Web API key.
- Added filesystem rescan, save snapshot retention/pruning, task timeout,
  and ROM patcher limits; changed the default Gunicorn concurrency to 2
  and exposed worker preload.
- RomM 5.5 requires users to let the first-start database migrations finish
  without restarting the add-on.

## 1.10.1

- Silence a benign `SyntaxWarning` printed at every startup by the pinned `mariadb`
  connector under Python 3.14 (invalid `\*` escape in an upstream docstring)

## 1.10.0

- Added configuration options for the new RomM 5.2–5.4 features:
  - Metadata: IGDB, MobyGames, UPC lookup keys; Demozoo, Pouët, CSDb, Playmatch,
    TheGamesDB, Flashpoint toggles; Steam metadata and HowLongToBeat enabled by
    default; configurable Hasheous/Playmatch API URLs
  - SMTP email notifications (host, port, auth, sender, security mode)
  - Performance tuning (scan workers, web server concurrency, DB pool recycle,
    7-Zip timeout, max saves per slot)
  - Library conversion (ROM Converto enable/timeout/concurrency)
  - CORS allowed origins and trusted forwarded IPs (for reverse-proxy setups)
  - Audit log retention, browser player disables (js-dos, PICO-8, EasyRPG),
    device install controls, RetroArch PSP serial map
- Fixed SSL support: RomM 5.x has no native TLS, so the add-on now injects a TLS
  listener into the bundled nginx and serves HTTPS on port **8443** (HTTP stays
  on 8080). Removed the obsolete `ROMM_HTTPS_*` environment overrides.
- Removed dead environment exports (`ROMM_LIBRARY_PATH`, `ROMM_ASSETS_PATH`,
  `ROMM_RESOURCES_PATH`, `ROMM_CONFIG_PATH`, `ROMM_HTTPS_*`) that RomM no longer reads
- Translators' note: `translations/en.yaml` expanded to cover all configuration options

## 1.9.0

- Updated RomM base image to `5.4.0`
- RomM 5.3.0 removed automatic filesystem-layout detection. The default layout
  (`roms/{platform}/{game}`) still works without changes, but a platform-first
  library (`{platform}/roms/{game}`) must now declare it explicitly in
  `config_path` (`filesystem.structure`), or RomM will refuse to start.

## 1.8.2

- Fixed RomM startup by granting nginx capabilities in the AppArmor profile

## 1.8.1

- Updated RomM base image to `5.1.0`

## 1.8.0

- Updated RomM base image to `5.0.0`
- Simplified startup script: RomM 5.0.0 manages valkey, gunicorn, nginx, and background workers internally
- Removed manual valkey/redis setup and nginx patching (handled by official init)
- Updated deep-scanning patch path for new backend location (`/backend/`)

## 1.7.1

- Updated RomM base image to `4.8.1`

## 1.7.0

- Updated RomM base image to `4.8.0`

## 1.6.1

- Updated RomM base image to latest stable release (`4.7.0`)
- Fixed base image tag format to match published Docker Hub tags

## 1.4.0

- Fixed `s6-overlay-suexec` fatal PID 1 error by preserving official RomM init
- Added official RomM process manager support (Nginx, Valkey, Gunicorn)
- Implemented persistent configuration via `/data/config/config.yml`
- Added automatic MariaDB add-on detection and service integration
- Resolved 502 Bad Gateway errors by correctly starting frontend services

## 1.2.9

- Fixed `ROMM_AUTH_SECRET_KEY` generation logic
- Implemented automatic 32-byte hex key generation if none is provided
- Optimized startup command to correctly trigger RomM backend through entrypoint script

## 1.2.8

- Added full entrypoint inspection
- Implemented heuristic command execution for RomM backend

## 1.2.7

- Added entrypoint inspection for debugging loop issues
- Improved service execution flow

## 1.2.6

- Fixed entrypoint detection by adding `/docker-entrypoint.sh` support
- Cleaned up startup discovery logs

## 1.2.5

- Added root directory discovery to find RomM entrypoint
- Added dynamic entrypoint detection
- Improved error reporting during startup

## 1.2.4

- Improved RomM entrypoint detection
- Added fallback for manual service start
- Added debugging logs for startup troubleshooting

## 1.2.3

- Removed risky path manipulations that caused permission errors
- Switched completely to environment variables for path mapping
- Added extra logging for path configuration

## 1.2.2

- Fixed path mapping permission denied errors by using environment variables
- Improved `s6-overlay` binary compatibility
- Cleaned up `finish` script to use `bashio` exit handlers

## 1.2.1

- Fixed `bashio` installation path and binary location
- Added `bash` symlink for better script compatibility
- Improved Dockerfile robustness for non-HASS base images

## 1.2.0

- Fixed Dockerfile issues (Alpine `apk` and dependency fixes)
- Fixed `s6-overlay` execution errors
- Added SSL support using `/ssl` mount
- Improved `bashio` installation logic

## 1.1.0

- Added Home Assistant Ingress support
- Added support for configurable host ports
- Updated documentation with local deployment instructions

## 1.0.0

- Initial release of RomM add-on
- Support for aarch64 and amd64 architectures
- Web interface on port 8080
- SQLite and external MariaDB/MySQL database support
- Metadata provider integration (ScreenScraper, RetroAchievements, SteamGridDB, Hasheous)
- Configurable library and assets paths
- AppArmor security profile
