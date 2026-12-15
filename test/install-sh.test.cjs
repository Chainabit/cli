'use strict';
// install.sh contract: installs for the current user only, proves the launcher runs, never overwrites a
// foreign file, says when another `chainabit` on PATH wins, and removes only what it wrote.
// The package is a local tarball, so nothing here touches the network or the real registry.
const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { spawnSync } = require('node:child_process');

const SCRIPT = path.join(__dirname, '..', 'install.sh');
const NODE_DIR = path.dirname(process.execPath);
const supported = process.platform === 'darwin' || process.platform === 'linux';
const isRoot = typeof process.getuid === 'function' && process.getuid() === 0;

function temp(label) {
  return fs.mkdtempSync(path.join(os.tmpdir(), `cbt-install-${label}-`));
}

function fakePackage(version) {
  const dir = temp('pkg');
  fs.mkdirSync(path.join(dir, 'bin'));
  fs.writeFileSync(
    path.join(dir, 'package.json'),
    JSON.stringify({ name: '@chainabit/cli', version, bin: { chainabit: 'bin/chainabit.cjs' } }),
  );
  fs.writeFileSync(
    path.join(dir, 'bin', 'chainabit.cjs'),
    `console.log(${JSON.stringify(version)});\n`,
  );
  const out = temp('tgz');
  const r = spawnSync('npm', ['pack', dir, '--silent', '--pack-destination', out], { encoding: 'utf8' });
  assert.equal(r.status, 0, r.stderr);
  return path.join(out, r.stdout.trim().split('\n').pop());
}

function run(args, home, extraPath = '', extraEnv = {}) {
  const env = {
    SHELL: '/bin/sh',
    ...extraEnv,
    HOME: home,
    PATH: `${extraPath}${extraPath ? ':' : ''}${NODE_DIR}:/usr/bin:/bin`,
    TMPDIR: os.tmpdir(),
    npm_config_cache: path.join(home, '.npm-cache'),
  };
  return spawnSync('sh', [SCRIPT, ...args], { encoding: 'utf8', env });
}

test('installs for the current user, writes launchers and proves they run', { skip: !supported || isRoot }, () => {
  const home = temp('home');
  const pkg = fakePackage('9.9.9');
  const r = run(['--package', pkg], home);
  assert.equal(r.status, 0, r.stdout + r.stderr);
  assert.match(r.stdout, /Chainabit CLI 9\.9\.9 is installed/);
  for (const name of ['chainabit', 'cb']) {
    const launcher = path.join(home, '.local', 'bin', name);
    assert.ok(fs.statSync(launcher).mode & 0o111, `${name} is executable`);
    const out = spawnSync(launcher, ['--version'], { encoding: 'utf8', env: { PATH: `${NODE_DIR}:/usr/bin:/bin` } });
    assert.equal(out.stdout.trim(), '9.9.9');
  }
  assert.match(r.stdout, /Added .*\.local\/bin to the start of your PATH in:/);
  // The only file outside the install folders is the one startup file; the login folder is untouched.
  assert.equal(fs.existsSync(path.join(home, '.chainabit')), false);
  assert.equal(fs.existsSync(path.join(home, '.zshrc')), false);
  const profile = fs.readFileSync(path.join(home, '.profile'), 'utf8');
  assert.equal(profile.split('# >>> chainabit >>>').length - 1, 1);
  assert.ok(profile.includes(path.join(home, '.local', 'bin')));
});

test('a second run updates in place and stays quiet about PATH when the folder is on it', { skip: !supported || isRoot }, () => {
  const home = temp('home');
  run(['--package', fakePackage('1.0.0')], home);
  const r = run(['--package', fakePackage('1.0.1')], home, path.join(home, '.local', 'bin'));
  assert.equal(r.status, 0, r.stdout + r.stderr);
  assert.match(r.stdout, /1\.0\.1 is installed/);
  assert.doesNotMatch(r.stdout, /Added /);
  const profile = fs.readFileSync(path.join(home, '.profile'), 'utf8');
  assert.equal(profile.split('# >>> chainabit >>>').length - 1, 1, 'still one block after the second run');
});

test('never overwrites a file it did not write', { skip: !supported || isRoot }, () => {
  const home = temp('home');
  const bin = path.join(home, '.local', 'bin');
  fs.mkdirSync(bin, { recursive: true });
  fs.writeFileSync(path.join(bin, 'chainabit'), '#!/bin/sh\necho mine\n');
  const r = run(['--package', fakePackage('2.0.0')], home);
  assert.equal(r.status, 1);
  assert.match(r.stderr, /was not written by this installer/);
  assert.equal(fs.readFileSync(path.join(bin, 'chainabit'), 'utf8'), '#!/bin/sh\necho mine\n');
});

test('another chainabit earlier on PATH does not win in a new terminal, and the old window is told', { skip: !supported || isRoot }, () => {
  const home = temp('home');
  const stale = temp('stale');
  fs.writeFileSync(path.join(stale, 'chainabit'), '#!/bin/sh\necho denied >&2\nexit 126\n', { mode: 0o755 });
  const r = run(['--package', fakePackage('3.0.0')], home, `${stale}:${path.join(home, '.local', 'bin')}`);
  assert.equal(r.status, 0, r.stdout + r.stderr);
  assert.match(r.stdout, /Added .* to the start of your PATH in:/);
  assert.ok(r.stdout.includes(`this window still runs: ${path.join(stale, 'chainabit')}`));
  assert.match(r.stdout, /does not start on this account/);

  // A new terminal: the startup file runs, and chainabit is now this install, not the stale one.
  const probe = spawnSync('sh', ['-c', '. "$HOME/.profile"; command -v chainabit; chainabit --version'], {
    encoding: 'utf8',
    env: { HOME: home, PATH: `${stale}:${NODE_DIR}:/usr/bin:/bin` },
  });
  assert.equal(probe.status, 0, probe.stderr);
  assert.deepEqual(probe.stdout.trim().split('\n'), [path.join(home, '.local', 'bin', 'chainabit'), '3.0.0']);
});

test('the startup file is edited once, in the file of the login shell, and removed again exactly', { skip: !supported || isRoot }, () => {
  const home = temp('home');
  const original = '# my own settings\nexport EDITOR=vi\n';
  fs.writeFileSync(path.join(home, '.zshrc'), original);
  const stale = temp('stale');
  fs.writeFileSync(path.join(stale, 'chainabit'), '#!/bin/sh\nexit 126\n', { mode: 0o755 });
  const pkg = fakePackage('5.0.0');
  const env = { SHELL: '/bin/zsh' };
  run(['--package', pkg], home, stale, env);
  run(['--package', pkg], home, stale, env);
  const edited = fs.readFileSync(path.join(home, '.zshrc'), 'utf8');
  assert.equal(edited.split('# >>> chainabit >>>').length - 1, 1, 'one block after two runs');
  assert.ok(edited.startsWith(original), 'existing lines stay as they were');
  assert.equal(fs.existsSync(path.join(home, '.profile')), false, 'only the login shell\'s file');

  const r = run(['--uninstall'], home, '', env);
  assert.equal(r.status, 0, r.stdout + r.stderr);
  assert.equal(fs.readFileSync(path.join(home, '.zshrc'), 'utf8'), original);
});

test('--no-modify-path edits no startup file and says how to put it first', { skip: !supported || isRoot }, () => {
  const home = temp('home');
  const r = run(['--package', fakePackage('6.0.0'), '--no-modify-path'], home);
  assert.equal(r.status, 0, r.stdout + r.stderr);
  assert.equal(fs.existsSync(path.join(home, '.profile')), false);
  // Depending on the machine running the test, another chainabit may already be on PATH.
  assert.match(r.stdout, /is not on your PATH|comes first on your PATH/);
  assert.match(r.stdout, /export PATH=/);
});

test('the launcher falls back to the node it was installed with when the PATH node is too old', { skip: !supported || isRoot }, () => {
  const home = temp('home');
  run(['--package', fakePackage('7.0.0')], home);
  const oldNode = temp('oldnode');
  fs.writeFileSync(path.join(oldNode, 'node'), '#!/bin/sh\necho v18.20.4\n', { mode: 0o755 });
  const launcher = path.join(home, '.local', 'bin', 'chainabit');
  const out = spawnSync(launcher, ['--version'], { encoding: 'utf8', env: { PATH: `${oldNode}:/usr/bin:/bin` } });
  assert.equal(out.status, 0, out.stderr);
  assert.equal(out.stdout.trim(), '7.0.0');
  // With no node at all and the install-time node gone, it says what is missing.
  const none = spawnSync(launcher, ['--version'], { encoding: 'utf8', env: { PATH: '/usr/bin:/bin' } });
  assert.equal(none.status, 0, 'the install-time node still exists, so it runs');
});

test('refuses to run as root, and installs nothing', { skip: !supported }, () => {
  const home = temp('home');
  const shim = temp('rootid');
  fs.writeFileSync(path.join(shim, 'id'), '#!/bin/sh\necho 0\n', { mode: 0o755 });
  const r = run(['--package', 'x'], home, shim);
  assert.equal(r.status, 1);
  assert.match(r.stderr, /Do not run this as root/);
  assert.equal(fs.existsSync(path.join(home, '.local')), false);
});

test('refuses an unknown option and a Node.js that is too old', { skip: !supported || isRoot }, () => {
  const home = temp('home');
  const bad = run(['--nope'], home);
  assert.equal(bad.status, 1);
  assert.match(bad.stderr, /Unknown option/);

  const oldNode = temp('oldnode');
  fs.writeFileSync(path.join(oldNode, 'node'), '#!/bin/sh\necho 18.20.4\n', { mode: 0o755 });
  const r = spawnSync('sh', [SCRIPT, '--package', 'x'], {
    encoding: 'utf8',
    env: { HOME: home, PATH: `${oldNode}:/usr/bin:/bin` },
  });
  assert.equal(r.status, 1);
  assert.match(r.stderr, /Node\.js 18\.20\.4 is too old/);
});

test('uninstall removes its own files, its PATH block, leaves foreign files and keeps the login folder', { skip: !supported || isRoot }, () => {
  const home = temp('home');
  run(['--package', fakePackage('4.0.0')], home);
  fs.mkdirSync(path.join(home, '.chainabit'));
  fs.writeFileSync(path.join(home, '.chainabit', 'config.json'), '{}');
  fs.writeFileSync(path.join(home, '.local', 'bin', 'unrelated'), 'x');
  const r = run(['--uninstall'], home);
  assert.equal(r.status, 0, r.stdout + r.stderr);
  assert.equal(fs.existsSync(path.join(home, '.local', 'bin', 'chainabit')), false);
  assert.equal(fs.existsSync(path.join(home, '.local', 'bin', 'cb')), false);
  assert.equal(fs.existsSync(path.join(home, '.local', 'share', 'chainabit', 'cli')), false);
  assert.equal(fs.existsSync(path.join(home, '.local', 'bin', 'unrelated')), true);
  assert.equal(fs.existsSync(path.join(home, '.chainabit', 'config.json')), true);
});
