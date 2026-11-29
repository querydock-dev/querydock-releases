# QueryDock

A fast, native database GUI client for PostgreSQL, MySQL, SQLite, and MongoDB.

This repository hosts the public installer and release downloads. The source code lives in a separate, private repository.

> [!NOTE]
> **Opening QueryDock on macOS for the first time**
>
> QueryDock isn't notarized by Apple yet, so the first time you open the `.dmg` download macOS shows *"QueryDock Not Opened"*. That's expected, and you only confirm it once:
>
> 1. Drag QueryDock to Applications and open it. When the message appears, click **Done**.
> 2. Open **System Settings → Privacy & Security** and scroll down to **Security**.
> 3. Next to *"QueryDock was blocked"*, click **Open Anyway**, enter your password, then click **Open**.
>
> Or run `xattr -cr /Applications/QueryDock.app` in Terminal. Homebrew and the [one-line installer](#install-on-macos-or-linux) below skip this step entirely.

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

- **macOS**: `_universal.dmg` for Apple silicon and Intel (macOS asks you to confirm once on first launch; see the note at the top)
- **Windows**: `-setup.exe` or `.msi`
- **Ubuntu, Debian, Mint**: `.deb`
- **Fedora, RHEL, openSUSE**: `.rpm`
- **Any other Linux**: `.AppImage`

## Verifying downloads

Each release includes a `SHA256SUMS.txt`:

```bash
shasum -a 256 -c SHA256SUMS.txt --ignore-missing
```
