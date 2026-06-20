# Machine Bootstrap

This folder keeps the setup script and package lists for the software you already install on this machine.

## Files

- `bootstrap.sh`: main entry point
- `packages/apt.txt`: apt packages to install
- `packages/debs.txt`: `.deb` installers to download and install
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

## Expanding It

Add new apt packages by dropping one package name per line into `packages/apt.txt`.
Add new downloaded installers by adding `filename|url` entries to `packages/debs.txt`.
Add more opt-in remote installers in `packages/remote.sh`.