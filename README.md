<p align="center"><img src="https://raw.githubusercontent.com/webship/element-steps/2.0.x/assets/logo.svg" alt="Element logo" width="120"></p>

# @webship.co/workspace-element

<!-- links:start -->
**Links:** [npm](https://www.npmjs.com/package/@webship.co/workspace-element) · [GitHub](https://github.com/webship/workspace-element) · [Issues](https://github.com/webship/workspace-element/issues) · [Releases](https://github.com/webship/workspace-element/releases) · [Webship Workspace](https://webship.co/docs/webship-workspace/1.0.x)
<!-- links:end -->

Element for the [Webship Workspace](https://github.com/webship/workspace) dashboard: a builder that makes the Element
web chat app with a local Matrix homeserver (Synapse) in containers, from their official open-source images (no
federation, no registration, no telemetry), with its accounts and the test settings of the step pack; a tool that reads
its status, the homeserver's API, its log and what it holds; the
[Element step pack](https://github.com/webship/element-steps) wired into the workspace's testing setup; and its AI
items (two agents, a skill, a command and two prompts), each listed in the workspace folder of its kind.

The workspace is container-based (DDEV by default): a site is a row like any other, so the row menus the core draws
(start, stop, launch, clone, remove, tests) work on it unchanged. The plugin claims its sites with a file of its own
(`.ddev/config.element.yaml`). The Tests menu's test users are the accounts `alice` and `bob`.

It is made from the reference platform plugin, `@webship.co/workspace-wordpress`.

## Install

```bash
cd ~/workspace
bash core/scripts/plugins.sh --require @webship.co/workspace-element --with-needs   # npm install into the dashboard
bash core/scripts/plugins.sh --activate element --with-needs                        # plugins.element in settings.yml
bash core/scripts/plugins.sh --install element                                      # commands, functions, args, AI items
bash core/scripts/plugins.sh --configure element                                    # nothing to configure: it has no settings file
```

Or the same steps with the core's command line, from the workspace: `webship-workspace plugin require element --with-needs`, then `plugin activate`, `plugin install` (and `plugin configure`) with the same name.

The same four steps are buttons on the dashboard's **Settings → Plugins** page. `--install` is idempotent.
`--uninstall` removes what it placed; an AI item you edited stays. `--remove element` then takes the package out
of the dashboard.

Everything the plugin carries lands in the folder it belongs to, when that folder is an active workspace folder:

| What | Lands in |
| --- | --- |
| `cmd-element-project.sh`, `cmd-tools-element-cli.sh` | every active sites folder: `dev/`, `test/`, `sandboxes/`, `demos/` |
| The agents `element-site-builder`, `element-tester` | `ai-agents/` |
| The skill `element-scenarios` | `ai-skills/` |
| The command `/element-test` | `ai-commands/` |
| The prompts `element-build-and-test`, `element-scenarios-for-an-area` | `ai-prompts/` |

There they are listed like any other item of the folder, and installed into Claude Code from there.

## What it needs

A workspace starts empty, so the manifest says what else this plugin needs (`needs`):

- one sites folder, for the builder and the tool: `dev`, `test`, `sandboxes`, `demos` (`dev` is the one added when none is there). The folder also carries `cmd-tools-testing.sh`, which this plugin's testing hook answers to.
- `ai-agents`, `ai-skills`, `ai-commands` and `ai-prompts`: the AI folders its agents, its skill, its command and its prompts are placed in.

`--require` says so, `--activate` and `--install` stop until the workspace has them, and `--with-needs` adds what is missing first:

```bash
bash core/scripts/plugins.sh --activate element --with-needs   # dev and the four AI folders are required, activated and installed first
bash core/scripts/plugins.sh --install element
```

Everything the builder runs for a site runs in containers, through the container tool the workspace already needs:
the homeserver and the web app are services of the project, and every call to the homeserver's API runs in its own
container. The plugin asks for no command of its own on the machine. Its sites run on DDEV, the workspace's default
runtime; the builder does not offer the other runtimes of the workspace yet.

A site is three containers, each capped at 1 GB: the web container (nginx in front of the two), `synapse` (the
homeserver, about 120 MB in use) and `elementweb` (the web app's own nginx, about 15 MB). Nothing is published on the
machine.

## A local homeserver, open-source images only

The web chat app and the homeserver are open source under the AGPL-3.0. The builder runs their official images
(`ghcr.io/element-hq/element-web`, `ghcr.io/element-hq/synapse`) at pinned releases and sets them up as a local test
server:

- **no federation** with any other server (the client API only, an empty federation allow-list, no key servers);
- **no registration**: the builder makes the accounts through the homeserver's shared-secret admin API, with a
  script that reads the password on stdin;
- no stats report, no metrics, no URL previews; in the web app no guests, no telemetry, no integration manager, no
  calls;
- the homeserver's secrets and signing key are made once per site (`0600`, in `.ddev/chat-data/`);
- no account of any hosted service, ever.

## What the package holds

| File | What it is |
| --- | --- |
| `commands/cmd-element-project.sh` | The builder, in the Build list as **Element (web chat with a local Matrix homeserver)**, installed in every sites folder |
| `commands/cmd-tools-element-cli.sh` | The run of a site: what it is, a path of the homeserver's API, a restart, its log, what it holds |
| `scripts/functions/fun-element.sh` | The functions both call, and the hooks the core's tools look for (`set_element_users`, `add_element_users`, `cancel_element_users` and `testing_configure_element`) |
| `scripts/args/arg-element.sh`, `scripts/args/arg-element-cli.sh` | Their arguments |
| `testing/site.feature` | The first feature a site gets when testing is set up |
| `ai/agents/`, `ai/skills/`, `ai/commands/`, `ai/prompts/` | The AI items |
| `features/element.feature` | The plugin's own webship-js feature, run against a dashboard with the plugin installed |
| `src/index.ts` | What the dashboard's assistant is told about Element |
| `i18n/en.json`, `i18n/ar.json` | The strings the plugin draws, and their Arabic |

## What is different from a CMS

| | WordPress (the reference plugin) | Element |
| --- | --- | --- |
| Project | `--project-type=wordpress` | `--project-type=php --webserver-type=nginx-fpm`, no database container; nginx sends `/_matrix/` to the homeserver and the rest to the web app |
| Recognised by | The DDEV project type | The file `.ddev/config.element.yaml`, the plugin's claim on the project |
| Getting the code | `wp core download` | The official images `ghcr.io/element-hq/synapse` (v1.167.1) and `ghcr.io/element-hq/element-web` (v1.12.38) |
| Install | `wp core install` | The homeserver's settings, secrets and signing key written by the builder; the web app's `config.json` |
| Database | MariaDB | SQLite in the homeserver's data folder |
| Accounts | WP-CLI | The homeserver's admin API (a service account of the builder holds the token, `0600`) |
| Removing it | `ddev delete` | The same; the data folder goes with the project |

No public domain and no account anywhere: the site answers at `https://<name>.ddev.site` through the container tool's
router, and that address is the homeserver's name.

## The commands

`bash <command> --help` is always safe.

### Build a site

```bash
cd ~/workspace/dev
bash cmd-element-project.sh elementsite --install --add-users   # the step pack's test settings and the two accounts
bash cmd-element-project.sh elementbare                         # the web app and the homeserver alone
```

| Flag | What it does |
| --- | --- |
| `--install` | The test settings of the step pack: rate limits wide enough for a suite that signs in at each scenario |
| `--add-users` | The accounts `alice` (Alice) and `bob` (Bob), with the workspace's shared test password |
| `--launch` | Open the web app when it is ready |

The site answers at `https://elementsite.ddev.site`: the web app at `/`, the homeserver's client API at `/_matrix/`.
A project of the same name is deleted first. The first build pulls the two images (about 550 MB); a build after that
takes about a minute.

### Work on a site

```bash
bash cmd-tools-element-cli.sh elementsite                                  # releases, test settings, what it holds
bash cmd-tools-element-cli.sh elementsite --api /_synapse/admin/v2/users   # a path of the homeserver's API
bash cmd-tools-element-cli.sh elementsite --restart                        # the project's containers restarted
bash cmd-tools-element-cli.sh elementsite --logs                           # the end of the homeserver's log
bash cmd-tools-element-cli.sh elementsite --counts                         # each account's rooms, the open invites
bash cmd-tools-add-users.sh elementsite element                            # the accounts again (they keep their rooms)
bash cmd-tools-cancel-users.sh elementsite element                         # the accounts locked (add-users unlocks them)
```

### Test a site

```bash
bash cmd-tools-testing.sh elementsite                  # webship-js, the step pack, its settings, a first feature
bash cmd-tools-testing.sh elementsite --run            # run the suite in the container
bash cmd-tools-testing.sh elementsite --run --path tests/features/site.feature
```

`cmd-tools-testing.sh` is the workspace's own. For an Element site it also adds `@webship-js/element-steps` to
`package.json`, lists its step definitions in `cucumber.js` after webship-js's own, writes the users registry of the
two accounts, the pack's settings, the console noise of the app (`javascript.ignore`), the tags that keep the pack's
assertions that must fail out of a normal run, and the site's address in place of the starter's
`http://localhost:8080`. It places `tests/features/site.feature` when the project has none. Run it again and it adds
what is missing and keeps what you changed.

A scenario of your own reads like this one, from the step pack's phrases (the skill `element-scenarios` lists
them by area):

```gherkin
Feature: Invites
  Scenario: An invite is declined
    Given I am logged in as "alice"
    When I create the room "Support"
    And I invite "bob" to the room
    And I leave the room "Support"
    And I log in as "bob"
    Then the room list should show an invite to the room "Support"
    When I decline the invite to the room "Support"
    Then the room list should not show an invite to the room "Support"
```

`tests/features/site.feature` and the features of the step pack pass on a site built with `--install --add-users`.

## The AI items

`ai/` in the package holds one folder per kind, the manifest's `ai` block names each item, and `--install` places it
in the workspace folder of that kind.

| Kind | Item | Use it to |
| --- | --- | --- |
| Agent | `element-site-builder` | Build, maintain or remove a site with the commands above, in containers only |
| Agent | `element-tester` | Set the testing stack up, look at the app in the Playwright MCP browser first, write scenarios from the pack's steps and run them; a suite leaves every room it makes and never writes a platform name into a step phrase |
| Skill | `element-scenarios` | Write a scenario from phrases that exist: the pack's steps by area, the accounts the build makes, the traps found on a real site, and four features that pass on a site with the test settings |
| Command | `/element-test <site> [feature or @tag]` | Run the suite of a site from inside a session: set up when missing, match every step, run, report what failed and why |
| Prompt | `element-build-and-test` | Start a session that builds a site, says what it is, sets the testing stack up and runs the first feature |
| Prompt | `element-scenarios-for-an-area` | Start a session that writes and runs the scenarios of one area of the chat app |

After `--install` each is in its folder on the dashboard. **Install** there puts an agent, a skill or a command into
Claude Code (`~/.claude/agents`, `~/.claude/skills`, `~/.claude/commands`), or from the command line:

```bash
cd ~/workspace/ai-agents   && bash cmd-tools-ai-items.sh element-tester --install
cd ~/workspace/ai-skills   && bash cmd-tools-ai-items.sh element-scenarios --install
cd ~/workspace/ai-commands && bash cmd-tools-ai-items.sh element-test --install
```

A prompt is not installed: it is the whole `claude …` launch command of a new session, and the dashboard's
**New screen** form lists it as a template. By hand, fill the placeholders in and run the command of the file from the
folder it names.

The items are written for any AI CLI, with Claude Code as the default shape: the frontmatter and the file layout are
Claude Code's, the body of each item is plain Markdown that names no tool or feature of one CLI, a command says in
words what its arguments are, and the text between the triple quotes of a prompt can be given to another AI CLI as it
is.

Every step phrase the items show is checked against the definitions of the step pack and of webship-js
(`tests/fixtures/step-definitions.txt`), and every command and flag against the plugin's own.

## Develop it

```bash
npm install     # builds dist/ (TypeScript)
npm run lint
npm test        # the manifest, the commands, the AI items, the functions against a scaffolded project
```

CI runs the same on Node.js 24 and 26, parses every shell script, and runs the plugin's `features/element.feature`
against a dashboard with this plugin installed (`webship/workspace/.github/workflows/plugin-browser-suite.yml`).

## Languages

The strings this plugin draws are in `i18n/en.json`, written from the sources by the core's extractor, and translated in `i18n/ar.json`, which the manifest's `translations` ships. On a dashboard drawn in Arabic the plugin's menus, pages and settings labels are in Arabic; an older dashboard shows the English text.

After changing a text a person reads, run `WORKSPACE_APP=<core>/core/workspace-app npm run i18n` and add its translation to each catalog: `npm test` fails on a string that is not in the catalogs.

## Licence

The plugin is under the ISC licence. The web chat app and the homeserver are under the AGPL-3.0; the plugin holds none
of their code: the builder runs their official images.

## Sponsor

Webship-js, its step packs, Webship Workspace and its plugins are free and open source. If they help your team, please [sponsor Webship](https://webship.co/sponsor). Sponsorship keeps them working with every new release of the platforms they test.

---

Logo: [Simple Icons](https://simpleicons.org) 16.37.0 `element.svg` (CC0-1.0), shown from the step pack's repository.
