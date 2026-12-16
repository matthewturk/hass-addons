# Home Assistant Add-on: RomM

## About

RomM (ROM Manager) is a beautiful, powerful, self-hosted ROM management solution for organizing and managing your retro gaming library.

## Features

- **ROM Library Management**: Organize your ROM collection with a beautiful web interface
- **Metadata Integration**: Automatically fetch metadata from many sources (ScreenScraper, RetroAchievements, SteamGridDB, Hasheous, IGDB, MobyGames, Steam, HowLongToBeat, LaunchBox, and more)
- **Multi-Platform Support**: Support for numerous gaming platforms and emulators
- **Cover Art & Screenshots**: Automatically download and display cover art and screenshots
- **Web Interface**: Modern, responsive web UI accessible from any device
- **Database Support**: MariaDB/MySQL or PostgreSQL required (MariaDB add-on recommended)
- **In-Browser Play**: Play ROMs directly in the browser via EmulatorJS and RuffleRS
- **Shared Savestates**: Share game saves and savestates with other users
- **Server-Side ROM Patching**: Apply patches to ROMs directly from the web UI
- **Granular Permissions**: Per-user and per-group permission controls

## Installation

### Prerequisites

**RomM requires a database.** The simplest way to provide this is by using the official Home Assistant **MariaDB add-on**.

1. Install the **MariaDB add-on** from the Add-on Store.
2. In the MariaDB add-on configuration, add a database for RomM:
   ```yaml
   databases:
     - romm
   logins:
     - database: romm
       password: your-secure-password
       username: romm-user
   ```
3. Start the MariaDB add-on.

### From Repository (Remote)

1. Add this repository to your Home Assistant add-on store: `https://github.com/matthewturk/hass-romm`
2. Install the "RomM" add-on.
3. In the RomM add-on **Configuration** tab:
   - If using the MariaDB add-on, the settings are optional as RomM will try to detect it automatically. For reliability, it is recommended to set:
     - `db_host`: `core-mariadb`
     - `db_name`: `romm`
     - `db_user`: `romm-user`
     - `db_passwd`: `your-secure-password`
4. Start the add-on.
5. Access RomM via the "Open Web UI" button or on port 8080

### Local Deployment (Manual)

If you want to deploy this add-on locally without using a remote GitHub repository:

1. Enable the **Samba share** or **SSH** add-on in Home Assistant to access your HA file system.
2. Create a folder named `romm` inside the `/addons` directory of your Home Assistant installation.
3. Copy all files from this repository's `romm/` folder (including `Dockerfile`, `config.yaml`, and the `rootfs` directory) into that new `/addons/romm/` directory.
4. In the Home Assistant UI, go to **Settings** > **Add-ons** > **Add-on Store**.
5. Click the three-dot menu in the upper right and select **Check for updates**.
6. A new section called **Local Add-ons** will appear at the top. Find "RomM" and click **Install**.

## Configuration

Options absent from an existing installation use the defaults in the current
add-on version. Explicitly configured values are preserved.

### Basic Configuration

The add-on requires minimal configuration to get started. At minimum, you should:

1. Set an authentication secret key (or one will be generated automatically)
2. Configure where your ROM library and assets will be stored

### Network and Ports

By default, the add-on is accessible via **Ingress** (the "Open Web UI" button in the Home Assistant sidebar).

If you want to access RomM directly via a port:

1. Go to the **Network** tab in the add-on settings.
2. Under the **8080/tcp** entry, you can change the host port from `8080` to any other available port (e.g., `8888`).
3. Click **Save** and restart the add-on.

To use HTTPS directly, see the [SSL Configuration](#ssl-configuration) section below — HTTPS is served on port **8443**.

### SSL Configuration

You can use your system-wide SSL certificates (e.g., from Let's Encrypt) with RomM:

1. Ensure your certificates are in the `/ssl` directory of your Home Assistant installation.
2. In the add-on configuration, set `ssl` to `true`.
3. Specify your `certfile` (default: `fullchain.pem`) and `keyfile` (default: `privkey.pem`).
4. RomM will now be accessible via HTTPS on port **8443**. Plain HTTP on port **8080** stays available (RomM 5.x has no native TLS, so this add-on adds the TLS listener to the bundled nginx).

**Note**: If you access RomM via **Ingress**, Home Assistant handles SSL automatically, and you do not need to enable this setting.

If you put RomM behind a reverse proxy, see [CORS and Reverse Proxy](#cors-and-reverse-proxy) below.

### Configuration Options

- **db_port**: Database port (default `3306`)
- **romm_base_url**: Public URL of this RomM instance
- **kiosk_mode**: Allow read-only browsing without login
- **timezone**: Time zone for logs and save version names (default `Etc/UTC`)
- **romm_session_secure_cookie**: Mark session and CSRF cookies Secure; enable with HTTPS
- **oidc_auth_params**: Optional JSON object of extra OIDC authorization parameters; leave empty if unused, or use `{}`.
- **demozoo_api_key**: Demozoo API key; setting it enables Demozoo
- **steam_api_key**: Steam Web API key for Steam achievement metadata
- **web_server_preload**: Import the application once and share memory across API workers
- **enable_rescan_on_filesystem_change** / **rescan_on_filesystem_change_delay**: Rescan automatically after filesystem changes
- **enable_scheduled_rescan** / **scheduled_rescan_cron**: Schedule recurring library rescans
- **snapshot_retention** / **snapshot_branch_lifetime_days**: Retain save sync snapshots and prune old branches
- **enable_scheduled_prune_snapshots** / **scheduled_prune_snapshots_cron**: Schedule snapshot pruning
- **task_timeout** / **task_result_ttl**: Control background task limits and result retention
- **rom_patcher_timeout** / **rom_patcher_max_file_size_bytes** / **rom_patcher_max_concurrency**: Control server-side ROM patching

- **library_path**: Path to your ROM library (default: `/media/romm/library`)
  - This is where you should place your ROM files
  - **Supported paths**: `/share/`, `/media/`, or `/config/` (with any subpath)
  - **Examples**:
    - `/media/romm/library` (default)
    - `/share/romm/library`
    - `/media/usb_drive/roms` (external drive)
    - `/config/roms` (config directory)
- **assets_path**: Path to store assets like covers, screenshots, saves and states (default: `/media/romm/assets`)
  - RomM will store uploaded saves, states, downloaded covers, and other metadata resources here.
  - By using a path in `/media/`, your covers and media will also be accessible via the Home Assistant Media Browser.
  - **Supported paths**: `/share/`, `/media/`, or `/config/` (with any subpath)
  - Can be on a different mount than library_path
- **resources_path**: Path to store metadata resources like covers, screenshots, and backgrounds (default: `/media/romm/resources`)
  - This is where RomM stores all downloaded metadata from ScreenScraper, etc.
  - **Supported paths**: `/share/`, `/media/`, or `/config/` (with any subpath)
- **config_path**: Path to the RomM configuration file (default: `/config/romm/config.yml`)
  - This allows you to edit advanced RomM settings (like netplay, controller mapping) directly in a YAML file
  - **Supported paths**: `/share/`, `/media/`, or `/config/` (with any subpath)
  - Using `/config/` (the default) makes it easily editable via the Home Assistant File Editor or VS Code add-ons.
- **auth_secret_key**: Secret key for authentication (leave empty to auto-generate)
  - Used to encrypt authentication tokens
  - If you don't provide one, a random key will be generated on each start
  - For persistence, generate one with: `openssl rand -hex 32`

### Database Configuration

RomM requires an external MariaDB/MySQL or PostgreSQL database. SQLite is not supported in recent versions of RomM.

The easiest way to set this up is using the Home Assistant **MariaDB add-on**:

1. Install the "MariaDB" add-on.
2. Configure it with a database and user (see Prerequisites section).
3. Set the following in RomM configuration:
   - **db_host**: `core-mariadb`
   - **db_name**: `romm`
   - **db_user**: `romm-user`
   - **db_passwd**: your chosen password

Alternatively, you can use any external MySQL/MariaDB server:

- **db_host**: Hostname or IP of your database server (e.g., `192.168.1.100`)
- **db_name**: Database name (default: `romm`)
- **db_user**: Database username (default: `romm-user`)
- **db_passwd**: Database password

#### Setting up MariaDB (Manual External Server)

If you are NOT using the HASS add-on but a separate server:

```sql
CREATE DATABASE romm;
CREATE USER 'romm-user'@'%' IDENTIFIED BY 'your-secure-password';
GRANT ALL PRIVILEGES ON romm.* TO 'romm-user'@'%';
FLUSH PRIVILEGES;
```

### Metadata Providers (Optional)

Configure API keys for metadata providers to enhance your library:

- **screenscraper_user / screenscraper_password**: ScreenScraper credentials
  - Register at https://www.screenscraper.fr/
- **retroachievements_api_key**: RetroAchievements API key
  - Get your key from https://retroachievements.org/
- **steamgriddb_api_key**: SteamGridDB API key
  - Get your key from https://www.steamgriddb.com/
- **igdb_client_id / igdb_client_secret**: IGDB credentials
  - Register at https://api-docs.igdb.com/#account-creation
- **mobygames_api_key**: MobyGames API key
  - Register at https://www.mobygames.com/info/api/
- **upc_lookup_api_key**: API key for the UPC barcode lookup used when adding physical games
  - Get a free key at https://upcitemdb.com/api/explorer

Providers that need no API key are enabled with these toggles (all default to `false` unless noted):

- **hltb_api_enabled**: HowLongToBeat game-length data (`true` — requires no key)
- **steam_api_enabled**: Steam storefront metadata for PC platforms (`true` — requires no key)
- **hasheous_api_enabled**: Hasheous metadata provider (`true` — requires no key)
- **launchbox_api_enabled**: LaunchBox metadata provider
- **demozoo_api_key**: Demozoo API key (setting it enables Demozoo metadata)
- **pouet_api_enabled**: Pouët (demoscene) metadata
- **csdb_api_enabled**: CSDb (Commodore Scene Database) metadata
- **playmatch_api_enabled**: Playmatch metadata
- **tgdb_api_enabled**: TheGamesDB metadata
- **flashpoint_api_enabled**: Flashpoint metadata

If you self-host the Hasheous API or a Playmatch instance, point RomM at them with
**hasheous_api_url** and **playmatch_api_url** (leave empty for the default public instances).

Note: IGDB, MobyGames, and other metadata providers require the API endpoints to be reachable from the add-on.

For more information on metadata providers, see: https://docs.romm.app/latest/Getting-Started/Metadata-Providers/

### Email Notifications (SMTP)

Leaving **smtp_host** empty keeps email-based notifications and password reset links off. To enable mail:

- **smtp_host**: SMTP server hostname or IP
- **smtp_port**: SMTP port (default `587`)
- **smtp_username** / **smtp_password**: login, when the server requires one
- **smtp_from**: sender address, e.g. `romm@example.com`
- **smtp_security**: `starttls` (default), `tls` (implicit TLS, usually port 465), or `none`

### Performance

Tune these depending on your hardware (defaults shown):

- **scan_workers**: parallel scan workers (`4`)
- **web_server_concurrency**: gunicorn API workers (`2` — raise only for several concurrent users)
- **db_pool_recycle_seconds**: recycle pooled DB connections (`300`)
- **seven_zip_timeout**: seconds before a 7-Zip operation times out (`180`)
- **max_saves_per_slot**: save versions kept per slot, newest first; `0` disables the cap (`50`)

### Library Conversion

- **rom_converto_enabled**: expose the *Convert ROM* task and format-converted downloads
- **rom_converto_timeout**: seconds per conversion operation (`600`)
- **rom_converto_max_concurrency**: conversions that run in parallel per worker (`2`)

### Audit Log

- **audit_log_retention_days**: days audit events are kept (`90`); `0` keeps them forever.

### CORS and Reverse Proxy

- **romm_cors_allowed_origins**: comma-separated origins allowed to call RomM cross-origin. Since RomM 5.4 this **denies all** cross-origin requests when empty, which breaks access from a separate frontend hosted on another origin. If you run RomM behind a reverse proxy on a different host/port, add its origin here (e.g. `https://romm.example.com`).
- **forwarded_allow_ips**: comma-separated proxies trusted to report the client IP (for rate limiting). Empty trusts loopback and the private ranges only.

### Browser Players and Devices

- **disable_jsdos** / **disable_pico8** / **disable_easyrpg**: hide those browser players from everyone when `true`.
- **device_install_enabled**: let administrators push ROMs to a device for install (`true`)
- **device_install_request_ttl_days**: days an unfinished install request waits for its device (`2`)
- **device_install_excluded_platform_slugs**: comma-separated platforms that can never be pushed (default excludes Windows variants)
- **sync_retroarch_psp_serial_map**: JSON map of PSP serial to extensionless ROM file name, used when a PSP save's title matches no ROM

## ROM Library Structure

As of RomM 5.3.0 the filesystem layout is no longer auto-detected. The default
layout is `roms/{platform}/{game}`, so place your ROMs in the configured library
path like this:

```
<your_configured_path>/
└── roms/
    ├── Nintendo - Nintendo Entertainment System/
    │   ├── Game1.nes
    │   └── Game2.nes
    ├── Nintendo - Super Nintendo Entertainment System/
    │   ├── Game1.sfc
    │   └── Game2.sfc
    └── Sony - PlayStation/
        ├── Game1.bin
        └── Game2.iso
```

If your library uses a different layout, notably a platform-first layout such as
`{platform}/roms/{game}`, you must declare it in `config_path`, or RomM will
refuse to start. For example:

```yaml
filesystem:
  structure:
    default: "{platform}/roms/{game}"
    firmware: "{platform}/bios"
```

See the [RomM folder structure docs](https://docs.romm.app/latest/getting-started/folder-structure/)
for all supported templates.

**Examples of library_path configurations:**

- Default: `/media/romm/library/`
- Shared folder: `/share/romm/library/`
- External USB drive: `/media/usb_drive/roms/`
- Network share: `/media/nas/gaming/roms/`
- Config directory: `/config/roms/`

**Important**: The folder names should match the platform names that RomM recognizes. RomM will automatically detect platforms based on folder names.

For detailed folder structure guidelines, see: https://docs.romm.app/latest/Getting-Started/Folder-Structure/

## Using External Storage

The add-on supports storing ROMs on external drives or network shares via the `/media` mount point.

### Setting up External Storage

1. **Mount your storage in Home Assistant**
   - USB drives, external hard drives, and network shares should be mounted to `/media`
   - Home Assistant automatically mounts USB drives under `/media/`
   - For network shares (NFS/SMB), configure them in Home Assistant's configuration

2. **Configure library_path**
   - Set `library_path` to point to your media location
   - Example: `/media/usb_drive/roms` or `/media/nas_share/gaming/roms`
   - The add-on will create the directory if it doesn't exist

3. **Verify access**
   - Check the add-on logs to ensure the path is accessible
   - The startup script will create directories and symlink them to RomM's expected paths

**Benefits of using /media:**

- Store large ROM collections on external drives
- Use network-attached storage (NAS) for centralized ROM management
- Separate ROM storage from Home Assistant's main storage

## Usage

1. After starting the add-on, access the web interface at `http://homeassistant.local:8080`
2. Create an admin account on first launch
3. Add your ROMs to the library path
4. Scan your library from the web interface
5. Enjoy your organized ROM collection!

## Known Limitations

- **Redis/Valkey**: Managed internally by RomM's init script. External Redis/Valkey configuration is not currently supported.

## Technical Notes

### RomM 5.5.2 Architecture

This add-on runs RomM 5.5.2, which manages all internal services (valkey, gunicorn, nginx, RQ scheduler/worker, and the filesystem watcher) via its official init script. The add-on only handles Home Assistant-specific integration (database detection, path mapping, SSL configuration).

### Frontend Development Mode

The official RomM Docker image runs the frontend with `npm run dev` (development mode). This is the official, supported way to run RomM in Docker. All features work correctly, and development mode is not problematic in self-hosted environments.

## Troubleshooting

### Cannot access the web interface

- Make sure port 8080 is not already in use by another service
- Check the add-on logs for any errors
- Verify that the add-on is running

### ROMs not detected

- Check that your ROM files are in the correct folder structure
- Make sure the paths are correctly configured in the add-on settings
- Verify that the add-on has read/write access to the library path
- Try refreshing/rescanning your library from the web interface

### ROM downloads or artwork return 404

Add-on versions 1.11.2 through 1.11.6 can serve ROMs and artwork from the wrong
path. Update or rebuild the add-on to version 1.11.7 or later and restart it.
This fix does not require deleting or rescanning your library.

### Database connection errors

- If using an external database, verify the connection details
- Check that the database server is running and accessible
- Verify that the database user has the correct permissions

## Support

For more information about RomM:

- Documentation: https://docs.romm.app/
- GitHub: https://github.com/rommapp/romm
- Home: https://romm.app/

For issues specific to this Home Assistant add-on:

- GitHub Issues: https://github.com/matthewturk/hass-romm/issues
