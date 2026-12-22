#!/usr/bin/env bash

# workspace-name: Element (web chat with a local Matrix homeserver)

# Installed by the Element plugin (plugins.sh --install element); __WORKSPACE__ is the workspace it was
# installed into.
#
# Build the Element web chat app with a local Matrix homeserver (Synapse) in containers, both from their official
# open-source images, at https://<name>.ddev.site: no federation, no registration, no telemetry; each container capped
# at 1 GB. With --install the test settings of the step pack, with --add-users the accounts alice and bob.

# Bootstrap.
# Find the workspace tooling from this script, so a fresh clone needs no setup.
WORKSPACE_SCRIPTS="${WORKSPACE_SCRIPTS:-$(cd "$(dirname "${BASH_SOURCE[0]}")/../core/scripts" && pwd)}";
source ${WORKSPACE_SCRIPTS}/bootstrap.sh || exit 1 ;

# Load workspace settings.
eval $(parse_yaml ${WORKSPACE_CONFIG}/workspace.__WORKSPACE__.settings.yml);

# Distribution.
distribution_name="element";
distribution_title="Element";
distribution_webroot="public";

ARGPARSE_DESCRIPTION="Build an ${distribution_title} web chat app with a local homeserver in __WORKSPACE__"
# The args file comes with the plugin: core/scripts/plugins/element/ is where plugins.sh --install puts it.
source ${WORKSPACE_SCRIPTS}/plugins/element/args/arg-element.sh || exit 1 ;

shift $#;

element_build ;
