// Compiles fastc to standalone native executables with scriptc and packages
// them for a GitHub release:
//
//   out/bin/fastc-<os>-<arch>             raw executables
//   out/release/fastc-<os>-<arch>.tar.gz  archives containing a single `fastc`
//   out/release/checksums.txt             sha256 of every archive
//
// Usage: bun run scripts/build-binaries.ts [target...]
//   e.g. bun run scripts/build-binaries.ts linux-x64 darwin-arm64
//
// Every target other than the host's own is cross-compiled, which needs zig
// (0.16) on PATH. macOS targets can only be built on a Mac.

import { $, which } from "bun";
import { mkdir, rm } from "node:fs/promises";

const TARGETS = {
  "darwin-arm64": "aarch64-macos",
  "darwin-x64": "x86_64-macos",
  // musl executables are fully static, so they run on any Linux distro.
  "linux-x64": "x86_64-linux-musl",
  "linux-arm64": "aarch64-linux-musl",
} as const;

type Target = keyof typeof TARGETS;

const ENTRY = "src/index.ts";
const BIN_DIR = "out/bin";
const RELEASE_DIR = "out/release";

const requested = process.argv.slice(2);
const unknown = requested.filter((t) => !(t in TARGETS));
if (unknown.length > 0) {
  console.error(
    `unknown target(s): ${unknown.join(", ")}\navailable: ${Object.keys(TARGETS).join(", ")}`,
  );
  process.exit(1);
}
const targets = (
  requested.length > 0 ? requested : Object.keys(TARGETS)
) as Target[];

const host = `${process.platform}-${process.arch}`;

if (process.platform !== "darwin" && targets.some((t) => t.startsWith("darwin-"))) {
  console.error("macOS targets can only be built on a Mac.");
  process.exit(1);
}
if (targets.some((t) => t !== host) && !which("zig")) {
  console.error(
    "zig is required to cross-compile (https://ziglang.org/download/). " +
      `Install it, or build only the host target: bun run build:bin ${host}`,
  );
  process.exit(1);
}

await rm("out", { recursive: true, force: true });
await mkdir(BIN_DIR, { recursive: true });
await mkdir(RELEASE_DIR, { recursive: true });

const checksums: string[] = [];

for (const target of targets) {
  const name = `fastc-${target}`;
  const bin = `${BIN_DIR}/${name}`;
  const archive = `${name}.tar.gz`;
  console.log(`building ${name}`);

  await $`scriptc build ${ENTRY} -o ${bin} --strip --no-keep-llvm --no-dynamic-tier-warning`
    .env({ ...process.env, SCRIPTC_TARGET: TARGETS[target] })
    .quiet();

  // The archive holds the executable under the plain name `fastc`.
  const stage = `out/stage/${target}`;
  await mkdir(stage, { recursive: true });
  await $`cp ${bin} ${stage}/fastc`;
  await $`COPYFILE_DISABLE=1 tar --no-xattrs --uid 0 --gid 0 -czf ${RELEASE_DIR}/${archive} -C ${stage} fastc`;

  const hasher = new Bun.CryptoHasher("sha256");
  hasher.update(await Bun.file(`${RELEASE_DIR}/${archive}`).arrayBuffer());
  checksums.push(`${hasher.digest("hex")}  ${archive}`);
}

await rm("out/stage", { recursive: true, force: true });
await Bun.write(`${RELEASE_DIR}/checksums.txt`, checksums.join("\n") + "\n");

console.log(`\n${checksums.join("\n")}\n\nwrote ${RELEASE_DIR}/`);
