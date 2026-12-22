# Changelog

## 1.0.0 (2026-12-22)

- First release: the builder `cmd-element-project.sh` (the Element web chat app and a local Matrix homeserver from
  their official open-source images in a DDEV project of its own: no federation, no registration, no telemetry; each
  container capped at 1 GB; `--install` gives it the test settings of `@webship-js/element-steps`, `--add-users` the
  accounts alice and bob), the CLI tool `cmd-tools-element-cli.sh` (status, `--api`, `--restart`, `--logs`,
  `--counts`), the user hooks of the core's tools, the testing hook that wires the step pack into the testing setup,
  and the AI items: the agents `element-site-builder` and `element-tester`, the skill `element-scenarios`, the command
  `/element-test` and two prompts.
