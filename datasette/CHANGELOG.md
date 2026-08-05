<!-- https://developers.home-assistant.io/docs/add-ons/presentation#keeping-a-changelog -->

## 1.0.8

- Add `writable` option: databases Datasette may modify in place are served
  mutable and excluded from the reload watcher, preventing restart loops
- Add `dashboards` option: auto-generate an overview dashboard per database
  (via `datasette-dashboards`), with no manual metadata required
- Generate a single combined metadata file (generated dashboards +
  `plugin_config` + `metadata_file`) that Datasette loads via `--metadata`;
  settings are now applied with `--setting`
- Fix `default_page_size`, `allow_download`, and `plugin_config` not being
  applied: Datasette 0.65 does not read `datasette.yaml`, so the previously
  generated configuration file was ignored

## 1.0.2

- Automatically restart the Datasette server when databases are added,
  removed, or modified, or when the metadata file changes
- Add `metadata_file` option for per-database titles, descriptions,
  licenses, and canned queries

## 1.0.1

- Fix Datasette startup by using `datasette.yaml` in the working directory
  instead of the deprecated `--config` flag

## 1.0.0

- Initial release
- Serve multiple SQLite databases from a shared directory
- Install and configure Datasette plugins at startup
- Immutable mode for read-only performance
- Configurable page size and download settings
