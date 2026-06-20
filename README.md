# Machine Bootstrap

This folder keeps the setup script and package lists for the software you already install on this machine.

## Files

- `bootstrap.sh`: main entry point
- `packages/apt.txt`: apt packages to install
- `packages/debs.txt`: `.deb` installers to download and install
- `sway/config`: source file for the symlinked sway config at `~/.config/sway/config`
- `swaywsr/config.toml`: source file for the symlinked swaywsr config at `~/.config/swaywsr/config.toml`
- `scripts/windows-focus.sh`: helper command installed as `~/.local/bin/windows-focus`
- `scripts/windows-focus-native.sh`: native helper command installed as `~/.local/bin/windows-focus-native`
- `packages/remote.sh`: optional remote installers such as Brave

## Usage

Dry run first:

```bash
bash bootstrap.sh --dry-run
```

Run the full bootstrap:

```bash
bash bootstrap.sh
```

Include optional remote installers:

```bash
bash bootstrap.sh --with-remote
```

The bootstrap also symlinks [sway/config](/home/carlos/setup/sway/config) into `~/.config/sway/config`.
It installs `swaywsr` from `https://github.com/pedroscaff/swaywsr` using cargo and symlinks [swaywsr/config.toml](/home/carlos/setup/swaywsr/config.toml) into `~/.config/swaywsr/config.toml`.
It builds and installs `windows` from `https://github.com/RadioNoiseE/windows` into `~/.local/bin/windows` and installs [scripts/windows-focus.sh](/home/carlos/setup/scripts/windows-focus.sh) as `~/.local/bin/windows-focus`.
It also installs [scripts/windows-focus-native.sh](/home/carlos/setup/scripts/windows-focus-native.sh) as `~/.local/bin/windows-focus-native`.
If bootstrap runs inside a sway session, it also reloads sway so the new config is picked up immediately.

## Expanding It

Add new apt packages by dropping one package name per line into `packages/apt.txt`.
Add new downloaded installers by adding `filename|url` entries to `packages/debs.txt`.
Add more opt-in remote installers in `packages/remote.sh`.