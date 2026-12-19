#!/usr/bin/env node
import { readFileSync } from 'node:fs';
import { resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

export function compareNextRelease(pkgVersion, nextVersion) {
  if (pkgVersion === nextVersion) return [];
  return [`package.json version ${pkgVersion} does not match next release version ${nextVersion}; the release pull request must set package.json to ${nextVersion}`];
}

async function main() {
  const { default: semanticRelease } = await import('semantic-release');
  const result = await semanticRelease({ dryRun: true, ci: false });
  if (!result || !result.nextRelease) {
    console.log('No release is due.');
    return;
  }
  const { version } = JSON.parse(readFileSync(resolve('package.json'), 'utf8'));
  const problems = compareNextRelease(version, result.nextRelease.version);
  if (!problems.length) {
    console.log(`package.json version ${version} matches next release version.`);
    return;
  }
  console.error(problems[0]);
  process.exitCode = 1;
}

if (process.argv[1] && resolve(process.argv[1]) === fileURLToPath(import.meta.url))
  main().catch((error) => {
    console.error(error);
    process.exitCode = 1;
  });
