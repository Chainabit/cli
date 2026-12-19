import assert from 'node:assert/strict';
import { test } from 'node:test';
import { compareNextRelease } from '../scripts/check-next-release-version.mjs';

test('package.json version equal to the next release passes', () => {
  assert.deepEqual(compareNextRelease('2.4.20', '2.4.20'), []);
});

test('a package.json version different from the next release fails', () => {
  assert.match(
    compareNextRelease('2.4.20', '2.4.21')[0],
    /2\.4\.20.*2\.4\.21.*release pull request must set package\.json to 2\.4\.21/,
  );
});
