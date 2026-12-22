#!/usr/bin/env bash

# Installed by the Element plugin (plugins.sh --install element); __WORKSPACE__ is the workspace it was
# installed into.
#
# The tools of an Element site of this workspace, in its containers: what the site is, a path of the homeserver's API,
# a restart, the homeserver's log, and what it holds that a test run could change.

# Bootstrap.
WORKSPACE_SCRIPTS="${WORKSPACE_SCRIPTS:-$(cd "$(dirname "${BASH_SOURCE[0]}")/../core/scripts" && pwd)}";
source ${WORKSPACE_SCRIPTS}/bootstrap.sh || exit 1 ;

# Load workspace settings.
eval $(parse_yaml ${WORKSPACE_CONFIG}/workspace.__WORKSPACE__.settings.yml);

distribution_name="element";

ARGPARSE_DESCRIPTION="The tools of an Element site of __WORKSPACE__: status, the homeserver's API, a restart, the log, the counts"
source ${WORKSPACE_SCRIPTS}/plugins/element/args/arg-element-cli.sh || exit 1 ;

shift $#;

element_cli_tool ;
