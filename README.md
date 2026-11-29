# QueryDock

A fast, native database GUI client for PostgreSQL, MySQL, SQLite, and MongoDB.

This repository hosts the public installer and release downloads. The source code lives in a separate, private repository.

## Install on macOS or Linux

**Homebrew**

```bash
brew install --cask querydock-dev/tap/querydock
```

**One-line installer (macOS and Linux)**

```bash
curl -fsSL https://raw.githubusercontent.com/querydock-dev/querydock-releases/main/install.sh | bash
```

On Linux the script picks the right package for you: `.deb` on Ubuntu, Debian and Mint (apt), `.rpm` on Fedora, RHEL and openSUSE (dnf, yum, zypper), and the AppImage on anything else. To choose yourself, set `QUERYDOCK_FORMAT=deb`, `rpm` or `appimage`:

```bash
curl -fsSL https://raw.githubusercontent.com/querydock-dev/querydock-releases/main/install.sh | QUERYDOCK_FORMAT=appimage bash
```

Homebrew is macOS only; on Linux use the script above.

## Manual downloads

From the [latest release](https://github.com/querydock-dev/querydock-releases/releases/latest):

- **Windows**: `-setup.exe` or `.msi`
- **Ubuntu, Debian, Mint**: `.deb`
- **Fedora, RHEL, openSUSE**: `.rpm`
- **Any other Linux**: `.AppImage`

## macOS "could not verify" warning

QueryDock builds aren't notarized by Apple yet. If macOS blocks the app on first launch, run:

```bash
xattr -cr /Applications/QueryDock.app
```

or open **System Settings → Privacy & Security** and click **Open Anyway**.

## Verifying downloads

Each release includes a `SHA256SUMS.txt`:

```bash
shasum -a 256 -c SHA256SUMS.txt --ignore-missing
```
