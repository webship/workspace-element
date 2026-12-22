#!/usr/bin/env bash

argparse "$@" <<ARGEOF || exit 1
parser.add_argument('PROJECT_NAME',
                    help='The Element project in this workspace.')
parser.add_argument('--api',
                    default="_none_",
                    help='Read a path of the homeserver\'s admin or client API with the builder\'s administrator token and print the answer. Example: --api /_synapse/admin/v2/users')
parser.add_argument('-r', '--restart',
                    action='store_true',
                    default=False,
                    help='Restart the project\'s containers (the homeserver, the web app and nginx).')
parser.add_argument('--logs',
                    action='store_true',
                    default=False,
                    help='Show the end of the homeserver\'s log.')
parser.add_argument('--counts',
                    action='store_true',
                    default=False,
                    help='Say what the homeserver holds that a test run could change (each account, its display name and rooms, and the invites left open), to compare test runs.')
ARGEOF
