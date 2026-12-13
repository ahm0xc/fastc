import { runSpeedTest } from "./commands";
import { VERSION } from "./version";

const HELP = `fastc/${VERSION}

Usage:
  $ fastc

Options:
  -h, --help     Display this message
  -v, --version  Display version number
`;

async function main(): Promise<void> {
  const args = process.argv.slice(2);

  for (const arg of args) {
    if (arg === "-h" || arg === "--help") {
      process.stdout.write(HELP);
      return;
    }
    if (arg === "-v" || arg === "--version") {
      console.log(`fastc/${VERSION}`);
      return;
    }
  }

  if (args.length > 0) {
    console.error(`fastc: unknown argument '${args[0]}'\n`);
    process.stderr.write(HELP);
    process.exitCode = 1;
    return;
  }

  await runSpeedTest();
}

main();
