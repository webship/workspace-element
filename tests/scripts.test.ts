import test from 'node:test';
import assert from 'node:assert';
import fs from 'fs';
import os from 'os';
import path from 'path';
import { spawnSync } from 'child_process';

// Compiled, these tests run from dist/tests, so the package root is one folder further up.
const PKG = fs.existsSync(path.join(__dirname, '..', 'package.json')) ? path.join(__dirname, '..') : path.join(__dirname, '..', '..');
const FUNCTIONS = path.join(PKG, 'scripts', 'functions', 'fun-element.sh');

// The cucumber.js webship-js scaffolds, as far as the testing hook reads it.
const SCAFFOLD = `module.exports = {
  default: {
    requireModule: ['tsx/cjs'],
    require: [
      'node_modules/webship-js/tests/step-definitions/**/*.js',          // Webship-js core step definitions.
      'tests/step-definitions/**/*.js',                                  // Your custom step definitions.
    ],
    paths: ['tests/features/**/*.feature'],
    worldParameters: {
      launchUrl: process.env.LAUNCH_URL || 'http://localhost:8080',
    },
  },
};
`;

/**
 * A project folder with the testing stack scaffolded, and the tooling folder the installer would have filled. An app
 * of this plugin has the builder's .ddev/config.element.yaml.
 */
function project(kind: 'element' | 'drupal') {
  const root = fs.mkdtempSync(path.join(os.tmpdir(), 'element-plugin-'));
  const dir = path.join(root, 'dev', 'site1');
  fs.mkdirSync(path.join(dir, '.ddev'), { recursive: true });
  fs.writeFileSync(path.join(dir, '.ddev', 'config.yaml'), `name: site1\ntype: ${kind === 'drupal' ? 'drupal11' : 'php'}\n`);
  if (kind === 'element') {
    fs.writeFileSync(path.join(dir, '.ddev', 'config.element.yaml'), 'web_environment:\n  - ELEMENT_SERVER_NAME=site1.ddev.site\n');
  }
  fs.writeFileSync(path.join(dir, 'cucumber.js'), SCAFFOLD);
  fs.writeFileSync(path.join(dir, 'package.json'), JSON.stringify({ name: 'site1', devDependencies: { 'webship-js': '^2.0.22' } }, null, 2));
  const scripts = path.join(root, 'core', 'scripts');
  const plugin = path.join(scripts, 'plugins', 'element');
  fs.mkdirSync(plugin, { recursive: true });
  fs.copyFileSync(path.join(PKG, 'testing/site.feature'), path.join(plugin, 'site.feature'));
  return { root, dir, scripts };
}

/**
 * Run bash with the plugin's functions sourced and `ddev` replaced by a recorder of its command lines.
 */
function bash(script: string, env: Record<string, string> = {}) {
  const fake = [
    'ddev() {',
    '  echo "ddev $*" >> "${DDEV_LOG:-/dev/null}" ;',
    '  local body ; body="$(printf "%s" "$*" | sed -n "s#.*--data-binary @/var/www/html/\\([^ ]*\\).*#\\1#p")" ;',
    '  if [ -n "${body}" ] && [ -f "${body}" ] ; then stat -c %a "${body}" >> "${DDEV_STDIN:-/dev/null}" ; cat "${body}" >> "${DDEV_STDIN:-/dev/null}" ; fi ;',
    '  case "$*" in',
    '    *"curl"*) echo \'{}\' ;;',
    '    *) if [ ! -t 0 ] ; then cat > /dev/null ; fi ;;',
    '  esac',
    '  return 0 ;',
    '}',
  ].join('\n');
  return spawnSync('bash', ['-c', `${fake}\nsource ${FUNCTIONS}\n${script}`], { encoding: 'utf8', env: { ...process.env, ...env } });
}

test('the core\'s user tools: alice and bob, sent to the homeserver in a script on stdin, no password printed', () => {
  const p = project('element');
  const sent = path.join(p.root, 'sent.py');
  const stub = `element_server_py() { cat >> "${sent}" ; echo "  sent" ; } ;`;
  const r = bash(`${stub} cd "${p.dir}" ; distribution_name=element ; set_\${distribution_name}_users ; echo "users=\${#users[@]}" ; add_\${distribution_name}_users ; cancel_\${distribution_name}_users`, { WORKSPACE_ROOT: p.root, WORKSPACE_SCRIPTS: p.scripts, doc_name: 'dev', PROJECT_NAME: 'site1' });
  assert.strictEqual(r.status, 0, r.stderr + r.stdout);
  assert.match(r.stdout, /^users=2$/m);
  assert.match(r.stdout, /Chat address: @alice:site1\.ddev\.site/);
  assert.match(r.stdout, /Display name: Bob/);
  assert.doesNotMatch(r.stdout, /dD\.123123ddd/, 'the password is never printed');
  const script = fs.readFileSync(sent, 'utf8');
  assert.match(script, /ROWS = \[\["alice", "Alice", "dD\.123123ddd"\],\["bob", "Bob", "dD\.123123ddd"\],\]/, 'the accounts go to the homeserver in the script');
  assert.match(script, /\/_synapse\/admin\/v2\/users\//, 'made through the admin API');
  assert.match(script, /"locked": True/, "removed by locking");
});

test('the builder refuses a bad name before it changes anything', () => {
  const p = project('element');
  const env = { WORKSPACE_ROOT: p.root, WORKSPACE_SCRIPTS: p.scripts, doc_name: 'dev', DDEV_LOG: path.join(p.root, 'ddev.log') };
  const fn = 'trim_project_name() { : ; } ; drop_database() { echo dropped ; } ; ddev_nodejs_version() { echo 24 ; } ; ddev_up() { : ; } ;';
  const name = bash(`${fn} element_build`, { ...env, PROJECT_NAME: 'My_Site' });
  assert.notStrictEqual(name.status, 0);
  assert.match(name.stdout, /must be small letters, digits and dashes/);
  assert.doesNotMatch(name.stdout, /dropped/, 'nothing was dropped');
});

test('the project files: the two services, nginx in front, the claim, the secrets once; wide rate limits with --install', () => {
  const p = project('element');
  const r = bash(`PROJECT_NAME=site1 ; element_write_ddev_config "${p.dir}" yes`);
  assert.strictEqual(r.status, 0, r.stderr);
  const compose = fs.readFileSync(path.join(p.dir, '.ddev', 'docker-compose.element.yaml'), 'utf8');
  assert.match(compose, /image: ghcr\.io\/element-hq\/synapse:v1\.167\.1/);
  assert.match(compose, /image: ghcr\.io\/element-hq\/element-web:v1\.12\.38/);
  assert.match(compose, /container_name: ddev-\$\{DDEV_SITENAME\}-synapse/, 'the compose variable is written for the container tool, not expanded');
  assert.doesNotMatch(compose, /docker\.sock:|\/proc:|\/sys:/, 'nothing of the host is mounted');
  const nginx = fs.readFileSync(path.join(p.dir, '.ddev', 'nginx_full', 'nginx-site.conf'), 'utf8');
  assert.match(nginx, /location ~ \^\(\/_matrix\|\/_synapse\/client\)/);
  assert.match(nginx, /\/\.well-known\/matrix\/client/);
  const config = JSON.parse(fs.readFileSync(path.join(p.dir, '.ddev', 'chat-data', 'config.json'), 'utf8'));
  assert.strictEqual(config.default_server_config['m.homeserver'].server_name, 'site1.ddev.site');
  const data = path.join(p.dir, '.ddev', 'chat-data', 'synapse');
  const homeserver = fs.readFileSync(path.join(data, 'homeserver.yaml'), 'utf8');
  assert.match(homeserver, /^server_name: "site1\.ddev\.site"$/m);
  assert.match(homeserver, /^rc_login:/m, 'the step pack\'s rate limits');
  for (const f of ['homeserver.yaml', 'secrets', 'signing.key']) {
    assert.strictEqual(fs.statSync(path.join(data, f)).mode & 0o777, 0o600, `${f} is for the owner only`);
  }
  const secrets = fs.readFileSync(path.join(data, 'secrets'), 'utf8');
  assert.match(bash(`element_is_installed "${p.dir}" && echo yes`).stdout, /^yes$/m);
  // Without --install: the homeserver's own limits; the secrets are kept.
  const bare = bash(`PROJECT_NAME=site1 ; element_write_ddev_config "${p.dir}" no`);
  assert.strictEqual(bare.status, 0, bare.stderr);
  assert.doesNotMatch(fs.readFileSync(path.join(data, 'homeserver.yaml'), 'utf8'), /^rc_login:/m);
  assert.strictEqual(fs.readFileSync(path.join(data, 'secrets'), 'utf8'), secrets, 'a rebuild keeps the secrets');
  assert.strictEqual(bash(`element_is_installed "${p.dir}" && echo yes`).stdout, '');
});

test('the testing hook adds the pack, the tags, the users and the pack\'s settings, once', () => {
  const p = project('element');
  const env = { WORKSPACE_ROOT: p.root, WORKSPACE_SCRIPTS: p.scripts, doc_name: 'dev', PROJECT_NAME: 'site1' };
  const first = bash(`testing_configure_element "${p.dir}"`, env);
  assert.strictEqual(first.status, 0, first.stderr + first.stdout);
  const pkg = JSON.parse(fs.readFileSync(path.join(p.dir, 'package.json'), 'utf8'));
  assert.strictEqual(pkg.devDependencies['@webship-js/element-steps'], '^2.0.0');
  const cucumber = fs.readFileSync(path.join(p.dir, 'cucumber.js'), 'utf8');
  assert.match(cucumber, /'node_modules\/webship-js\/tests\/step-definitions\/\*\*\/\*\.js',.*\n\s+'node_modules\/@webship-js\/element-steps\/tests\/step-definitions\/\*\*\/\*\.js',/, 'the pack after webship-js');
  assert.match(cucumber, /tags: process\.env\.CUCUMBER_TAGS \|\| 'not @wip and not @must-fail',/);
  assert.match(cucumber, /chat: \{ serverName: .*noticeWait: Number\(process\.env\.CHAT_NOTICE_WAIT\) \|\| 1500 \},/, 'the pack\'s settings');
  assert.match(cucumber, /javascript: \{ mode: .*ignore: 'Failed to load resource\|status of \(401\|403\|404\)/, 'the console noise of the app');
  assert.match(cucumber, /users: \{\n\s+alice: \{ username: 'alice', password: 'dD\.123123ddd', name: 'Alice' \},\n\s+bob: /, 'the users registry');
  assert.match(cucumber, /process\.env\.LAUNCH_URL \|\| 'https:\/\/site1\.ddev\.site'/, 'the address of the app');
  const feature = fs.readFileSync(path.join(p.dir, 'tests', 'features', 'site.feature'), 'utf8');
  assert.match(feature, /Given I am logged in as "alice"/, 'a first feature');
  // A second run adds nothing and resets nothing.
  const again = bash(`testing_configure_element "${p.dir}"`, env);
  assert.strictEqual(again.status, 0, again.stderr);
  assert.strictEqual(fs.readFileSync(path.join(p.dir, 'cucumber.js'), 'utf8'), cucumber, 'the second run changes nothing in cucumber.js');
});

test('the testing hook leaves a project of another platform alone', () => {
  const p = project('drupal');
  const r = bash(`testing_configure_element "${p.dir}"`, { WORKSPACE_ROOT: p.root, WORKSPACE_SCRIPTS: p.scripts, doc_name: 'dev', PROJECT_NAME: 'site1' });
  assert.strictEqual(r.status, 0, r.stderr);
  assert.strictEqual(fs.readFileSync(path.join(p.dir, 'cucumber.js'), 'utf8'), SCAFFOLD);
  assert.strictEqual(r.stdout, '');
});
