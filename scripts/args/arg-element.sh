#!/usr/bin/env bash

argparse "$@" <<ARGEOF || exit 1
parser.add_argument('PROJECT_NAME',
                    help='The name of the project: its folder, its DDEV project, its host name and the name of its homeserver.')
parser.add_argument('-i', '--install',
                    action='store_true',
                    default=False,
                    help='Give the homeserver the test settings of the step pack: rate limits wide enough for a suite that signs in at each scenario. Without it the homeserver keeps its own limits.')
parser.add_argument('-a', '--add-users',
                    action='store_true',
                    default=False,
                    help='Make the default accounts alice (Alice) and bob (Bob) with the workspace\'s shared password, through the homeserver\'s admin API. What the test scenarios log in as.')
parser.add_argument('-l', '--launch',
                    action='store_true',
                    default=False,
                    help='Open the web chat app in a browser when it is ready.')
ARGEOF
