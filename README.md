# fastc

A fast internet speed test CLI powered by fast.com.

![Demo](https://raw.githubusercontent.com/ahm0xc/fastc/main/assets/demo.gif)

## Installation

### Install script (macOS and Linux)

Downloads a standalone native binary. No Node.js required.

```bash
curl -fsSL https://raw.githubusercontent.com/ahm0xc/fastc/main/install.sh | sh
```

The script detects your OS and CPU, verifies the download's checksum, and installs `fastc` to `/usr/local/bin` (or `~/.local/bin` if that isn't writable, adding it to your `PATH`). Run it again to update.

| Variable | Effect |
| --- | --- |
| `FASTC_VERSION` | Install a specific version, e.g. `0.0.5` (default: latest) |
| `FASTC_INSTALL_DIR` | Install into this directory instead |
| `FASTC_NO_MODIFY_PATH=1` | Never edit your shell profile |

Binaries are available for macOS 14+ (Apple silicon and Intel) and Linux (x64 and arm64, any distro). To uninstall, delete the `fastc` binary.

### npm

```bash
npm i -g @ahm0xc/fastc
```

## Usage

Run the speed test with a single command:

```bash
fastc
```

The test measures both **download** and **upload** speeds using fast.com's infrastructure. Results are displayed in Mbps (or Gbps for connections above 1 Gbps).

## How it works

`fastc` fetches test targets from fast.com, runs concurrent download and upload streams for ~10 seconds each, and reports your measured throughput. It automatically handles token refresh when needed.

## Development

```bash
bun install
bun run build      # npm bundle -> dist/index.js
bun run build:bin  # native binaries -> out/release/ (cross-compiling needs zig 0.16)
```

Native binaries are compiled with [scriptc](https://github.com/vercel-labs/scriptc). To release, bump `version` in `package.json` and push a matching tag (`git tag v0.0.5 && git push --tags`); the release workflow builds the binaries and attaches them to a GitHub release, which is where `install.sh` downloads from.

## Support

- **Issues**: https://github.com/ahm0xc/fastc/issues
- **Author**: [ahm0xc](https://www.ahm0xc.me/)
