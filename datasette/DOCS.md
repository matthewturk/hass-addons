# Home Assistant Add-on: Datasette

## Overview

This add-on runs [Datasette](https://datasette.io/), a powerful tool for
exploring and publishing SQLite databases. It provides an interactive web
interface and full JSON API for any SQLite database files placed in a
configured directory.

Datasette supports a rich ecosystem of over 150 plugins for visualization,
full-text search, authentication, and more.

---

## Getting started

1. Place one or more SQLite database files (`.db`, `.sqlite`, or `.sqlite3`)
   in the directory specified by **Database directory** (default:
   `/share/datasette/`).
2. Start the add-on.
3. Open the **Web UI** or navigate to `http://<home-assistant-ip>:8001/`.

All `.db` files in the directory are automatically discovered and served.

### Automatic reloading

The add-on monitors the database directory (and the configured metadata
file) every few seconds. When it detects that a database was added, removed,
or modified — or that the metadata file changed — it automatically restarts
the Datasette server so the new state is served. You do not need to restart
the add-on manually when updating your data.

Databases listed under the [`writable`](#writable) option are excluded from
this monitor, so Datasette (or a plugin) can write to them in place without
triggering a restart loop. Changes to writable databases are picked up
immediately because Datasette reads them live.

> **Note:** In immutable mode, a database that is currently being written to
> will only be re-read after the write completes and the restart fires. It
> is best to write new database files to a temporary location and then move
> them into the directory.

---

## Configuration options

### `port`

**Default:** `8001`

The TCP port the Datasette server listens on inside the container. Enable
port forwarding in the **Network** tab to access it from other devices.

### `database_dir`

**Default:** `/share/datasette`

Path to a directory containing SQLite database files. All databases in this
directory are served by Datasette. The directory is mounted read-only.

Example:

```yaml
database_dir: /share/datasette
```

You can also use a subdirectory of `/media`:

```yaml
database_dir: /media/my-data/databases
```

### `metadata_file`

**Default:** `""` (no metadata)

Path to a `metadata.json` or `metadata.yaml` file (under `/share` or
`/media`) that describes your databases. This is passed to Datasette via its
`-m` flag.

Metadata lets you attach human-readable titles and descriptions, licensing
and source information, canned queries, and more to your databases, tables,
and columns. Changes to this file are detected automatically (see
[Automatic reloading](#automatic-reloading)).

Each database is referenced by its **filename without the extension** — for
example `stats.db` is `stats` and `books.db` is `books`. This means you can
configure each database, and every table within it, individually:

```json
{
  "title": "My Data",
  "license": "CC BY 4.0",
  "license_url": "https://creativecommons.org/licenses/by/4.0/",
  "source": "My data collection",
  "databases": {
    "stats": {
      "title": "Statistics",
      "description": "Usage analytics",
      "tables": {
        "scores": {
          "title": "High Scores",
          "sort_desc": "score",
          "size": 20,
          "columns": { "score": "Points earned" }
        }
      },
      "queries": {
        "top_ten": {
          "sql": "select * from scores order by score desc limit 10",
          "title": "Top 10 players"
        }
      }
    },
    "books": {
      "title": "Books",
      "description": "Book catalog",
      "source": "Local library",
      "tables": {
        "books": {
          "label_column": "title"
        }
      }
    }
  }
}
```

What you can configure per database and per table:

- **Database level** (`databases.<name>`): `title`, `description`,
  `source`/`source_url`, `license`/`license_url`, `about`/`about_url`.
- **Table level** (`databases.<name>.tables.<table>`): `title`,
  `description`, `sort`/`sort_desc` (default sort order), `size`
  (per-table page size), `sortable_columns`, `label_column` (which column
  foreign-key links use as their label), `columns` (per-column
  descriptions), `units`, and `hidden: true` to hide a table from the
  listing.
- **Canned queries** (`databases.<name>.queries.<name>`): named,
  parameterized queries shown in the database page's "Queries" section and
  served at `/<database>/<query-name>`. Each entry supports `sql`, `title`,
  and `description_html`.

SQLite views are configured in the database itself with `CREATE VIEW` and
are listed alongside tables automatically; you can still attach per-view
metadata (such as `size` and `sortable_columns`) under `tables.<view_name>`.

> **Tip:** You do *not* need to drop a `metadata.json` into the database
> directory. The `metadata_file` option above works in both immutable and
> non-immutable mode. (Datasette only auto-loads a `metadata.json` sitting in
> the directory when the directory itself is passed as an argument — i.e.
> in non-immutable mode, where the add-on passes `database_dir` directly.)

The add-on merges this file with the [generated dashboards](#dashboards) and
[`plugin_config`](#plugin_config) into a single combined metadata file that
Datasette reads on every start. Where keys overlap, this file wins over
`plugin_config`, which wins over the generated dashboards.

### `plugins`

**Default:** `""` (no plugins)

Space-separated list of Datasette plugins to install from PyPI at startup.
Plugins are installed using `pip3 install --break-system-packages` into a
persistent directory under `/data`, so they survive container restarts.

Plugins are only reinstalled when this list changes. If the list is
unchanged on a restart, no package is downloaded and PyPI is not contacted.
Wheel downloads are also cached under `/data` for when you do add or change
plugins. Changing this list replaces the installed plugins wholesale.

Examples:

```yaml
plugins: datasette-vega
plugins: datasette-vega datasette-cluster-map
plugins: datasette-graphql datasette-gzip
```

See the [Datasette plugins directory](https://datasette.io/plugins) for a
full list of available plugins.

### `plugin_config`

**Default:** `""` (no plugin configuration)

YAML configuration for installed plugins. This is merged into the combined
metadata file under the `plugins:` key, which is how Datasette 0.65 reads
plugin configuration. Indentation must be relative to the `plugins:` key.

Example for `datasette-cluster-map`:

```yaml
plugins: datasette-cluster-map
plugin_config: |
  datasette-cluster-map:
    latitude_column: lat
    longitude_column: lng
```

Example for multiple plugins:

```yaml
plugins: datasette-cluster-map datasette-hashed-urls
plugin_config: |
  datasette-cluster-map:
    latitude_column: lat
    longitude_column: lng
  datasette-hashed-urls:
    max_age: 3600
```

If you configure `datasette-dashboards` here, your configuration is merged
with the [generated dashboards](#dashboards): generated entries fill the
gaps, and any key you define overrides the generated one (e.g. to tweak a
single chart's query or title).

You can reference environment variables in plugin configuration using
Datasette's `$env` secret syntax, which lets you avoid putting credentials in
the configuration. Any variable set via the [`secrets`](#secrets) option below
(plus any variable already present in the container environment) is available:

```yaml
plugins: datasette-auth-github
plugin_config: |
  datasette-auth-github:
    client_id:
      "$env": DATASETTE_AUTH_GITHUB_CLIENT_ID
    client_secret:
      "$env": DATASETTE_AUTH_GITHUB_CLIENT_SECRET
```

### `secrets`

**Default:** `[]` (no secrets)

A list of secrets from your Home Assistant `secrets.yaml` to expose to
Datasette as environment variables. Each entry has two fields:

- **`env`**: the environment variable name the secret should be available as.
- **`secret`**: a reference to a secret in your Home Assistant `secrets.yaml`
  file, written as `"!secret <name>"`. **The quotes are required.**

The Supervisor resolves the `!secret` reference before the add-on starts, so
the actual secret value never needs to be typed into this configuration. Only
the secrets you list here are exposed — other entries in `secrets.yaml` are
never passed into the add-on. Values are exported as environment variables for
the Datasette process only; they are not written into the Datasette
configuration file.

Example — using `DATASETTE_AUTH_GITHUB_CLIENT_ID` with
`datasette-auth-github`:

```yaml
# secrets.yaml
github_client_id: abc123
github_client_secret: supersecret
```

```yaml
# Add-on configuration
plugins: datasette-auth-github
secrets:
  - env: DATASETTE_AUTH_GITHUB_CLIENT_ID
    secret: "!secret github_client_id"
  - env: DATASETTE_AUTH_GITHUB_CLIENT_SECRET
    secret: "!secret github_client_secret"
plugin_config: |
  datasette-auth-github:
    client_id:
      "$env": DATASETTE_AUTH_GITHUB_CLIENT_ID
    client_secret:
      "$env": DATASETTE_AUTH_GITHUB_CLIENT_SECRET
```

### `default_page_size`

**Default:** `50`

Number of rows displayed per page. Users can override this per-query by
adding `?_size=N` to the URL.

### `allow_download`

**Default:** `false`

When enabled, users can download the raw `.db` files from the Datasette
web interface.

### `immutable`

**Default:** `true`

When enabled, databases are served in immutable mode using Datasette's `-i`
flag. This provides significantly better performance because Datasette can
assume the files will not change while running and can skip certain
checks. Because the add-on restarts the server when it detects file changes
(see [Automatic reloading](#automatic-reloading)), updated databases are
still picked up automatically.

**Enable this** unless you need Datasette to write to some databases (which
requires the `datasette-write` plugin and writable mounts). If you need a
mix, keep immutable mode on and list the writable ones under
[`writable`](#writable).

### `writable`

**Default:** `[]` (no writable databases)

List of database filenames that Datasette is allowed to write to in place.
These databases are:

- served **mutable** (without Datasette's `-i` flag), so Datasette and its
  plugins can modify them; and
- **excluded from the reload watcher**, so those writes never trigger a
  restart loop.

This works in both modes, but it matters most in immutable mode (the
default): a writable database is the only one Datasette can modify there.

Example:

```yaml
immutable: true
writable:
  - notes.db
```

> **Note:** Writing to a database requires the mount to be writable. The
> default maps (`/share` and `/media`) are read-only; to write in place, put
> the database in a directory you map read-write (or a path under `/data`).

### `dashboards`

**Default:** `true`

When enabled, the add-on generates a default overview dashboard for every
database: one table chart per table and view, served by
[`datasette-dashboards`](https://github.com/rclement/datasette-dashboards).
See [Dashboards](#dashboards) below.

Set to `false` to disable automatic dashboard generation.

### `extra_args`

**Default:** `""` (no extra arguments)

Additional command-line arguments passed to the `datasette serve` command.

Examples:

```yaml
extra_args: "--crossdb"
extra_args: "--crossdb --cors"
```

---

## Dashboards

When [`dashboards`](#dashboards) is enabled (the default), the add-on
automatically generates an overview dashboard for each database in the
database directory, so adding a new database is enough — there is no
metadata to write by hand.

- Install the plugin once:
  ```yaml
  plugins: datasette-dashboards==0.5.1
  ```
  (`0.5.1` is the last version compatible with the Datasette version pinned
  by this add-on; newer releases target Datasette 1.0.)
- Each database gets a dashboard at `/-/dashboards/<name>-overview` with one
  table chart per table/view (`SELECT * FROM ... LIMIT 100`).
- All dashboards are listed at `/-/dashboards`.

To customize a generated dashboard — change a chart's query or title, hide a
table, or add filters — define your own `datasette-dashboards` block in
[`plugin_config`](#plugin_config) (or in [`metadata_file`](#metadata_file))
and reference the same dashboard/chart keys. Your entries are merged over
the generated ones, so you only need to override the parts you care about:

```yaml
plugin_config: |
  datasette-dashboards:
    notes-overview:
      title: My Notes
      charts:
        notes:
          title: Recent notes
          query: SELECT title, body FROM notes ORDER BY id DESC LIMIT 20
```

---

## Accessing from other add-ons

When port forwarding is not enabled, the Datasette server is accessible from
other Home Assistant add-ons at:

```
http://supervisor/addons/self_ip/8001/
```

Or using the internal network IP:

```
http://<home-assistant-ip>:8001/
```

---

## Common plugin recipes

### Full-text search

```yaml
plugins: datasette-configure-fts
```

Then visit `/-/configure-fts` in the Datasette UI to enable FTS on your
tables.

### GraphQL API

```yaml
plugins: datasette-graphql
```

Every database gets a `/<database>/-/graphql` endpoint automatically.

### Gzip compression

```yaml
plugins: datasette-gzip
```

---

## Troubleshooting

### No databases found

Ensure your database files have one of these extensions: `.db`, `.sqlite`,
`.sqlite3`. They must be in the top level of the configured directory (not
in subdirectories).

### Plugin installation fails

Some plugins may require compilation of C extensions. If a plugin fails to
install, check the add-on logs for error details. Not all plugins are
compatible with every Datasette version.

### Permission denied on database directory

Ensure the directory exists and is accessible within the Home Assistant
file system. Common locations:

- `/share/datasette/` - Create via the **Media** browser or SSH
- `/media/your-folder/` - Any subdirectory of `/media`
