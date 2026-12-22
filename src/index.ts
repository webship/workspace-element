/**
 * Element for Webship Workspace: a platform plugin (the web chat app with a local Matrix homeserver).
 *
 * What the package carries is placed by the installer from the manifest: the builder and the CLI tool in the sites
 * folders, their functions and argparse under core/scripts/plugins/element/ (with the first feature of an app),
 * and its AI items (ai/ in this package) in the folder of their kind: the agents in AI Agents, the skill in AI Skills,
 * the command in AI Commands, the prompts in AI Prompts. The dashboard needs nothing drawn for it: the builder is in
 * the Build list because it is a cmd-*-project.sh, the row menus are the core's, the AI items are listed like any
 * other. What register() adds is what the assistant is told.
 *
 * Everything the dashboard is asked for goes through `api`; this package requires nothing from the dashboard's own
 * files, so it can be installed from npm and removed without a trace.
 */

import type { PluginApi } from '@webship.co/workspace-plugin-api';

/**
 * The plugin's name. An Element site is a DDEV project of type php (nginx in front of the web chat app and its
 * homeserver): the plugin claims it with .ddev/config.element.yaml, and the core's tools call its functions under
 * element.
 */
export const PLATFORM = 'element';

/** The commands the installer places in every sites folder. */
export const COMMANDS = ['cmd-element-project.sh', 'cmd-tools-element-cli.sh'];

/** The agents the installer places in the AI Agents folder. */
export const AGENTS = ['element-site-builder', 'element-tester'];

/** The skill the installer places in the AI Skills folder (a folder each, with its SKILL.md). */
export const SKILLS = ['element-scenarios'];

/** The slash command the installer places in the AI Commands folder. */
export const AI_COMMANDS = ['element-test'];

/** The prompts the installer places in the AI Prompts folder: each a whole launch command for a new session. */
export const PROMPTS = ['element-build-and-test', 'element-scenarios-for-an-area'];

/** What the assistant is told about Element in this workspace. */
export function assistantContext(): string {
  return [
    'Element (a plugin, @webship.co/workspace-element): the web chat app with a local Matrix homeserver is built with',
    '`bash cmd-element-project.sh <name> --install --add-users` from a sites folder (dev, test, sandboxes, demos):',
    'a DDEV project of type php with no database container, whose nginx sends https://<name>.ddev.site to the web app',
    'and /_matrix/ to the homeserver (the official open-source images ghcr.io/element-hq/element-web and ghcr.io/element-hq/synapse at pinned releases, AGPL-3.0).',
    'A local server only: no federation, no registration, no stats report, no metrics, no telemetry, no integration manager, no calls; each container is capped at 1 GB.',
    '`--install` gives the homeserver the test settings of the step pack @webship-js/element-steps (wide rate limits); `--add-users` makes the accounts alice (Alice) and bob (Bob).',
    '`bash cmd-tools-element-cli.sh <name>` says what the site is; `--api <path>` reads a path of the homeserver\'s admin or client API,',
    '`--restart` restarts the project, `--logs` shows the homeserver\'s log, `--counts` says what it holds that a test run could change.',
    '`bash cmd-tools-testing.sh <name>` sets up webship-js with the Element step pack; `--run` runs the suite.',
    `For Element work, hand over to the agents ${AGENTS.map((a) => `\`${a}\``).join(' and ')}.`,
    `The plugin also places the skill ${SKILLS.map((a) => `\`${a}\``).join(', ')} (the step pack's phrases, by area) in ai-skills/,`,
    `the command ${AI_COMMANDS.map((a) => `\`/${a} <site>\``).join(', ')} in ai-commands/ and the prompts ${PROMPTS.map((a) => `\`${a}\``).join(' and ')} in ai-prompts/.`,
    'Never turn on federation or registration, never connect the site to another homeserver or a hosted service, and never add telemetry.',
  ].join(' ');
}

export function register(api: PluginApi): void {
  api.addAssistantContext(assistantContext);
}
