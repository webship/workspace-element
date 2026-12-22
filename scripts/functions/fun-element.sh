#!/usr/bin/env bash

# Element for the Webship Workspace: make the Element web chat app with a local Matrix homeserver (Synapse), both from
# their official open-source images, in a project of its own; make and remove its accounts; read its status, its API,
# its log and what it holds; and wire its step pack into the testing setup.
#
# Placed by `plugins.sh --install element` in core/scripts/plugins/element/functions/, where bootstrap sources it
# after the core's own functions. Everything runs in the project's containers (DDEV by default), never on the host:
#   web         nginx: /_matrix/ to the homeserver, /.well-known/matrix/client, the rest to the web app;
#   synapse     the homeserver, the client API only (no federation, no registration, no stats report, no metrics),
#               SQLite, its settings, secrets and signing key in .ddev/chat-data/synapse (0600, made once);
#   elementweb  the web chat app with a config.json for this homeserver only (no guests, no registration, no telemetry,
#               no integration manager, no calls).
# Both are AGPL-3.0; each container is capped at 1 GB. The homeserver's name is the project's address, so an account
# is @<name>:<project>.ddev.site.
#
# DDEV has no project type for it, so a project is recognised by a file (.ddev/config.element.yaml, written by the
# builder), and four names are the ones the core's tools look for:
#   set_element_users          the default accounts: alice (Alice) and bob (Bob)   (cmd-tools-add-users.sh <project> element)
#   add_element_users          make them, or give them their password back          (the same tool, and --add-users of the builder)
#   cancel_element_users       lock them                                            (cmd-tools-cancel-users.sh <project> element)
#   testing_configure_element  the step pack in the testing stack (cmd-tools-testing.sh <project>)

# The step pack the chat app is tested with and the release line it is required at.
readonly ELEMENT_STEPS_PACKAGE='@webship-js/element-steps';
readonly ELEMENT_STEPS_VERSION='^2.0.0';

# The releases of the two images.
readonly ELEMENT_SERVER_VERSION="${ELEMENT_SERVER_VERSION:-v1.167.1}";
readonly ELEMENT_CLIENT_VERSION="${ELEMENT_CLIENT_VERSION:-v1.12.38}";

# The default accounts: a handle each (its user name), its display name, and the workspace's shared test password.
function set_element_users() {
  users=(alice bob);
  user_alice_name='Alice' ;
  user_bob_name='Bob' ;
  local u ;
  for u in "${users[@]}" ; do
    printf -v "user_${u}_password" '%s' 'dD.123123ddd' ;
  done
}

# Is this folder an Element project? The builder leaves .ddev/config.element.yaml in it.
function element_is_project() {
  [ -f "${1}/.ddev/config.element.yaml" ] ;
}

# Go to the project a tool was asked about, or say why not.
function element_enter_project() {
  local project_path="${WORKSPACE_ROOT}/${doc_name}/${PROJECT_NAME}";
  if [ ! -d "${project_path}" ] ; then
    echo "No project ${PROJECT_NAME} in ${WORKSPACE_ROOT}/${doc_name}." ;
    return 1 ;
  fi
  if ! element_is_project "${project_path}" ; then
    echo "${doc_name}/${PROJECT_NAME} is not an Element project (it has no .ddev/config.element.yaml)." ;
    return 1 ;
  fi
  cd "${project_path}" || return 1 ;
}

# The files the container tool is told about the project: the two services, nginx in front of them, the memory caps,
# the homeserver's settings (its secrets and signing key made once), the web app's config, and the plugin's claim on
# the project. $2 is "yes" for the step pack's test settings: rate limits wide enough for a suite that signs in at each
# scenario.
function element_write_ddev_config() {
  local project_path="$1" install="$2" server_name="${PROJECT_NAME}.ddev.site" ;
  mkdir -p "${project_path}/.ddev/nginx_full" "${project_path}/.ddev/chat-data/synapse" "${project_path}/public" || return 1 ;
  chmod 700 "${project_path}/.ddev/chat-data" ;
  cat > "${project_path}/.ddev/config.element.yaml" <<YAMLEOF
# Element in this project. Written by the Element builder of the workspace; build again rather than editing by hand.
# The web container serves no files of its own: its nginx sends /_matrix/ to the homeserver ("synapse") and the rest
# to the web app ("elementweb"), .ddev/docker-compose.element.yaml. ELEMENT_SERVER_NAME is the homeserver's name.
web_environment:
  - ELEMENT_SERVER_NAME=${server_name}
YAMLEOF
  cat > "${project_path}/.ddev/docker-compose.element.yaml" <<YAMLEOF
# Written by the Element builder of the workspace. Both images are the official open-source (AGPL-3.0) ones.
#   synapse     the homeserver: the client API only on port 8008, SQLite; .ddev/chat-data/synapse holds its settings,
#               secrets, signing key, database and media.
#   elementweb  the web chat app (its own nginx on port 8080) with .ddev/chat-data/config.json.
services:
  web:
    mem_limit: 1g
  synapse:
    image: ghcr.io/element-hq/synapse:${ELEMENT_SERVER_VERSION}
    container_name: ddev-\${DDEV_SITENAME}-synapse
    restart: "no"
    environment:
      SYNAPSE_CONFIG_PATH: /data/homeserver.yaml
      UID: "$(id -u)"
      GID: "$(id -g)"
    expose:
      - "8008"
    mem_limit: 1g
    memswap_limit: 1g
    labels:
      com.ddev.site-name: \${DDEV_SITENAME}
      com.ddev.approot: \${DDEV_APPROOT}
    volumes:
      - ./chat-data/synapse:/data
  elementweb:
    image: ghcr.io/element-hq/element-web:${ELEMENT_CLIENT_VERSION}
    container_name: ddev-\${DDEV_SITENAME}-elementweb
    restart: "no"
    environment:
      ELEMENT_WEB_PORT: "8080"
    expose:
      - "8080"
    mem_limit: 1g
    memswap_limit: 1g
    labels:
      com.ddev.site-name: \${DDEV_SITENAME}
      com.ddev.approot: \${DDEV_APPROOT}
    volumes:
      - ./chat-data/config.json:/app/config.json:ro
YAMLEOF
  cat > "${project_path}/.ddev/nginx_full/nginx-site.conf" <<'NGINXEOF'
# Written by the Element builder of the workspace. /_matrix/ and /_synapse/client/ go to the homeserver ("synapse",
# plain HTTP port 8008), /.well-known/matrix/client names this address as the homeserver, the rest goes to the web app
# ("elementweb", port 8080). DDEV's router ends HTTPS and forwards plain HTTP here.
map $http_x_forwarded_proto $forwarded_scheme {
    default $http_x_forwarded_proto;
    ''      $scheme;
}
server {
    listen 80 default_server;
    listen 443 ssl default_server;
    ssl_certificate /etc/ssl/certs/master.crt;
    ssl_certificate_key /etc/ssl/certs/master.key;
    include /etc/nginx/monitoring.conf;
    error_log /dev/stdout info;
    access_log /var/log/nginx/access.log;
    client_max_body_size 50m;
    resolver 127.0.0.11 valid=10s ipv6=off;
    location = /.well-known/matrix/client {
        default_type application/json;
        add_header Access-Control-Allow-Origin "*";
        return 200 '{"m.homeserver":{"base_url":"$forwarded_scheme://$host"}}';
    }
    location ~ ^(/_matrix|/_synapse/client) {
        set $homeserver http://synapse:8008;
        proxy_pass $homeserver;
        proxy_set_header Host $host;
        proxy_set_header X-Forwarded-Proto $forwarded_scheme;
        proxy_set_header X-Forwarded-For $remote_addr;
        proxy_http_version 1.1;
        proxy_read_timeout 300;
    }
    location / {
        set $client http://elementweb:8080;
        proxy_pass $client;
        proxy_set_header Host $host;
        proxy_set_header X-Forwarded-Proto $forwarded_scheme;
        proxy_set_header X-Forwarded-For $remote_addr;
        proxy_http_version 1.1;
    }
}
NGINXEOF
  cat > "${project_path}/.ddev/chat-data/config.json" <<JSONEOF
{
  "default_server_config": { "m.homeserver": { "base_url": "https://${server_name}", "server_name": "${server_name}" } },
  "disable_custom_urls": true,
  "disable_guests": true,
  "disable_3pid_login": true,
  "default_federate": false,
  "default_theme": "light",
  "show_labs_settings": false,
  "room_directory": { "servers": ["${server_name}"] },
  "integrations_ui_url": null,
  "integrations_rest_url": null,
  "integrations_widgets_urls": null,
  "bug_report_endpoint_url": null,
  "setting_defaults": {
    "UIFeature.registration": false, "UIFeature.passwordReset": false, "UIFeature.deactivate": false,
    "UIFeature.feedback": false, "UIFeature.voip": false, "UIFeature.widgets": false,
    "UIFeature.identityServer": false, "UIFeature.thirdPartyId": false, "UIFeature.urlPreviews": false,
    "UIFeature.locationSharing": false, "UIFeature.shareSocial": false
  }
}
JSONEOF
  chmod 644 "${project_path}/.ddev/chat-data/config.json" ;
  # The homeserver's settings: written each build (the secrets are kept), with the wide rate limits of the step pack
  # when asked for. The secrets and the signing key are made once and stay with the project.
  SERVER_NAME="${server_name}" INSTALL="${install}" DATA="${project_path}/.ddev/chat-data/synapse" python3 - <<'PYEOF' || return 1
import base64, os, secrets
data = os.environ["DATA"]
def private(path, content):
    fd = os.open(path, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600)
    os.write(fd, content.encode()); os.close(fd)
keep = os.path.join(data, "secrets")
if not os.path.exists(keep):
    private(keep, "\n".join(secrets.token_urlsafe(32) for _ in range(3)) + "\n")
registration, macaroon, form = open(keep).read().split()
if not os.path.exists(os.path.join(data, "signing.key")):
    seed = base64.b64encode(secrets.token_bytes(32)).decode().rstrip("=")
    private(os.path.join(data, "signing.key"), "ed25519 a_%s %s\n" % (secrets.token_hex(2), seed))
name = os.environ["SERVER_NAME"]
text = f"""# Written by the Element builder of the workspace: a local homeserver, the client API only, no federation, no
# registration (the builder makes the accounts through the shared-secret admin API), no stats report, no metrics.
server_name: "{name}"
public_baseurl: "https://{name}/"
pid_file: /data/homeserver.pid
listeners:
  - port: 8008
    tls: false
    type: http
    x_forwarded: true
    bind_addresses: ['0.0.0.0']
    resources:
      - names: [client]
        compress: false
database:
  name: sqlite3
  args:
    database: /data/homeserver.db
media_store_path: /data/media_store
signing_key_path: /data/signing.key
registration_shared_secret: "{registration}"
macaroon_secret_key: "{macaroon}"
form_secret: "{form}"
enable_registration: false
report_stats: false
enable_metrics: false
url_preview_enabled: false
trusted_key_servers: []
suppress_key_server_warning: true
federation_domain_whitelist: []
allow_public_rooms_over_federation: false
presence:
  enabled: false
"""
if os.environ.get("INSTALL") == "yes":
    text += """# The test settings of the step pack: rate limits wide enough for a suite that signs in at each scenario.
rc_login:
  address: { per_second: 50, burst_count: 500 }
  account: { per_second: 50, burst_count: 500 }
  failed_attempts: { per_second: 50, burst_count: 500 }
rc_message: { per_second: 50, burst_count: 500 }
rc_joins:
  local: { per_second: 50, burst_count: 500 }
rc_invites:
  per_room: { per_second: 50, burst_count: 500 }
  per_user: { per_second: 50, burst_count: 500 }
"""
private(os.path.join(data, "homeserver.yaml"), text)
PYEOF
  printf '%s\n' '<!doctype html><title>Chat</title><p>Every request of this project goes to the chat app or its homeserver.</p>' > "${project_path}/public/index.html" ;
}

# A command in the web container, with stdin closed: an open stdin pipe keeps some tools waiting for input when a
# builder runs in the background.
function element_web() { ddev exec "$*" < /dev/null ; }

# A Python script run in the homeserver's container as the owner of its data, read from stdin (a password in it never
# goes on a command line). It starts with the helpers below: call() for the homeserver's API, steward() for an
# administrator's access token (a service account with no password a person knows, kept in the data folder, 0600).
function element_server_py() {
  { cat <<'PYEOF'
import hashlib, hmac, json, os, secrets, sys, urllib.request, urllib.error
BASE = "http://localhost:8008"
SECRET = open("/data/homeserver.yaml").read().split('registration_shared_secret: "', 1)[1].split('"', 1)[0]
def call(method, path, body=None, token=None):
    req = urllib.request.Request(BASE + path, method=method, data=json.dumps(body).encode() if body is not None else None)
    req.add_header("Content-Type", "application/json")
    if token: req.add_header("Authorization", "Bearer " + token)
    with urllib.request.urlopen(req, timeout=30) as r:
        return json.load(r)
def steward():
    path = "/data/steward-token"
    if os.path.exists(path):
        token = open(path).read().strip()
        try:
            call("GET", "/_matrix/client/v3/account/whoami", token=token)
            return token
        except Exception:
            pass
    nonce = call("GET", "/_synapse/admin/v1/register")["nonce"]
    password = secrets.token_urlsafe(24)
    mac = hmac.new(SECRET.encode(), digestmod=hashlib.sha1)
    mac.update(b"\x00".join([nonce.encode(), b"steward", password.encode(), b"admin"]))
    token = call("POST", "/_synapse/admin/v1/register", {"nonce": nonce, "username": "steward", "password": password, "admin": True, "mac": mac.hexdigest()})["access_token"]
    fd = os.open(path, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600)
    os.write(fd, token.encode()); os.close(fd)
    return token
PYEOF
    cat ; } | docker exec -i -u "$(id -u):$(id -g)" "ddev-${PROJECT_NAME}-synapse" python3 - ;
}

# Wait until the homeserver and the web app answer in the project.
function element_wait() {
  local i ;
  for i in $(seq 1 90) ; do
    if element_web "curl -fsS --max-time 5 http://synapse:8008/health" 2>/dev/null | grep -q OK \
      && element_web "curl -fsS --max-time 5 http://elementweb:8080/config.json" > /dev/null 2>&1 ; then
      return 0 ;
    fi
    sleep 2 ;
  done
  echo "The homeserver or the web app did not answer; the last lines of their logs:" ;
  ddev logs -s synapse --tail 20 < /dev/null 2>&1 | tail -20 ;
  ddev logs -s elementweb --tail 10 < /dev/null 2>&1 | tail -10 ;
  return 1 ;
}

# The releases of the homeserver (from its API) and of the web app (from its image).
function element_release() {
  local server ;
  server="$(element_web "curl -fsS --max-time 10 http://synapse:8008/_synapse/admin/v1/server_version" 2>/dev/null | python3 -c 'import json,sys; print(json.load(sys.stdin).get("server_version","unknown"))' 2>/dev/null || echo 'not answering')" ;
  echo "homeserver ${server}, web app ${ELEMENT_CLIENT_VERSION}" ;
}

# Were the step pack's test settings given (--install)? The homeserver's settings then carry its wide rate limits.
function element_is_installed() {
  grep -q '^rc_login:' "${1:-.}/.ddev/chat-data/synapse/homeserver.yaml" 2>/dev/null ;
}

# Make the default accounts (set_element_users), or give an account that is there its password and display name
# back; it keeps its rooms. In the project folder, or the project a tool was asked about.
function add_element_users() {
  if ! element_is_project "." ; then element_enter_project || return 1 ; fi
  [ "${#users[@]}" -gt 0 ] || set_element_users ;
  local u n p rows="" ;
  for u in "${users[@]}" ; do
    n="user_${u}_name"; p="user_${u}_password";
    echo " ---------------------------------------------------------------- ";
    echo "      User name: ${u}";
    echo "   Display name: ${!n:-${u}}";
    echo "   Chat address: @${u}:${PROJECT_NAME}.ddev.site";
    echo " ================================================================= ";
    rows="${rows}$(U="${u}" N="${!n:-${u}}" P="${!p}" python3 -c 'import json,os; print(json.dumps([os.environ["U"], os.environ["N"], os.environ["P"]]))'),";
  done
  { printf 'SERVER = %s\nROWS = [%s]\n' "\"${PROJECT_NAME}.ddev.site\"" "${rows}" ; cat <<'PYEOF'
token = steward()
for name, display, password in ROWS:
    user = "@%s:%s" % (name, SERVER)
    call("PUT", "/_synapse/admin/v2/users/" + user, {"password": password, "displayname": display, "admin": False, "deactivated": False, "locked": False, "logout_devices": False}, token=token)
    print("  %s: ready" % user)
PYEOF
  } | element_server_py || return 1 ;
}

# Lock the default accounts: they can no longer sign in and their sessions stop working; add_element_users unlocks
# them. (Locking, not deactivating: the homeserver gives a deactivated account back only after its own background
# updates of a new database have run.)
function cancel_element_users() {
  if ! element_is_project "." ; then element_enter_project || return 1 ; fi
  [ "${#users[@]}" -gt 0 ] || set_element_users ;
  { printf 'SERVER = %s\nNAMES = %s\n' "\"${PROJECT_NAME}.ddev.site\"" "$(printf '"%s" ' "${users[@]}" | python3 -c 'import json,sys; print(json.dumps(sys.stdin.read().replace("\"","").split()))')" ; cat <<'PYEOF'
token = steward()
for name in NAMES:
    user = "@%s:%s" % (name, SERVER)
    try:
        call("GET", "/_synapse/admin/v2/users/" + user, token=token)
    except urllib.error.HTTPError:
        print("  %s: not there" % user)
        continue
    call("PUT", "/_synapse/admin/v2/users/" + user, {"locked": True}, token=token)
    print("  %s: locked" % user)
PYEOF
  } | element_server_py ;
}

# Build an Element project from nothing: the containers, with --install the step pack's test settings, with
# --add-users the default accounts.
function element_build() {
  trim_project_name ;
  if ! [[ "${PROJECT_NAME}" =~ ^[a-z0-9]([a-z0-9-]*[a-z0-9])?$ ]] ; then
    echo "The project name \"${PROJECT_NAME}\" must be small letters, digits and dashes: it is the host name of the site." ;
    exit 1 ;
  fi
  local project_path="${WORKSPACE_ROOT}/${doc_name}/${PROJECT_NAME}" ;

  cd ${WORKSPACE_ROOT}/${doc_name} || exit 1 ;

  drop_database ;
  rm -rf "${PROJECT_NAME}" ;
  mkdir -p "${PROJECT_NAME}" ;
  cd "${project_path}" || exit 1 ;

  # nginx in the web container (in front of the two services), no database container.
  ddev config --project-type=php --docroot=public --webserver-type=nginx-fpm --project-name=${PROJECT_NAME} \
    --omit-containers=db --nodejs-version=$(ddev_nodejs_version) < /dev/null || exit 1 ;
  element_write_ddev_config "${project_path}" "${INSTALL}" || exit 1 ;
  ddev_up start -y || exit 1 ;
  element_wait || exit 1 ;

  if [ "${INSTALL}" == 'yes' ] ; then
    echo "  the test settings of ${ELEMENT_STEPS_PACKAGE}: rate limits wide enough for a suite that signs in at each scenario" ;
  fi
  if [ "${ADD_USERS}" == 'yes' ] ; then
    set_element_users ;
    add_element_users || exit 1 ;
  fi
  echo "${doc_name} ${PROJECT_NAME} has been built: Element ($(element_release)), a local homeserver with no federation." ;
  echo "Go to https://${PROJECT_NAME}.ddev.site" ;

  if [ "${LAUNCH}" == 'yes' ] ; then
    ddev launch ;
  fi

  cd ${WORKSPACE_ROOT}/${doc_name};
}

# What the homeserver holds that a test run could change, one line each, to compare test runs: each account (but the
# builder's own service account) with its display name and how many rooms it is in, and the invites left open.
function element_counts() {
  element_server_py <<'PYEOF'
token = steward()
users = call("GET", "/_synapse/admin/v2/users?guests=false&deactivated=true&locked=true&limit=500", token=token)["users"]
for u in sorted(users, key=lambda u: u["name"]):
    if u["name"].startswith("@steward:"):
        continue
    rooms = call("GET", "/_synapse/admin/v1/users/%s/joined_rooms" % u["name"], token=token)["joined_rooms"]
    print("%s: %s, %d rooms%s" % (u["name"], u.get("displayname"), len(rooms), "".join(", " + k for k in ("locked", "deactivated") if u.get(k))))
seen = 0
for room in call("GET", "/_synapse/admin/v1/rooms?limit=500", token=token).get("rooms", []):
    for event in call("GET", "/_synapse/admin/v1/rooms/%s/state" % room["room_id"], token=token)["state"]:
        if event.get("type") == "m.room.member" and event.get("content", {}).get("membership") == "invite":
            seen += 1
print("open invites: %d" % seen)
PYEOF
}

# A path of the homeserver's API, read with the builder's administrator token (/_synapse/admin/... or
# /_matrix/client/...).
function element_api() {
  { printf 'PATH_ = %s\n' "$(P="$1" python3 -c 'import json,os; print(json.dumps(os.environ["P"]))')" ; cat <<'PYEOF'
print(json.dumps(call("GET", PATH_, token=steward()), indent=2))
PYEOF
  } | element_server_py ;
}

# What cmd-tools-element-cli.sh does: the first of --api, --restart, --logs, --counts that was asked for; with none of
# them, what the site is.
function element_cli_tool() {
  trim_project_name ;
  element_enter_project || exit 1 ;

  if ! ddev describe -j 2>/dev/null | grep -q '"status":"running"' ; then
    ddev start -y < /dev/null || exit 1 ;
  fi

  if [ ! "${API}" == '_none_' ] ; then
    if ! [[ "${API}" =~ ^/(_synapse/admin|_matrix/client)/[A-Za-z0-9/_.?=\&%@:!-]*$ ]] ; then
      echo "--api takes a path of the homeserver's admin or client API, such as /_synapse/admin/v2/users." ;
      exit 1 ;
    fi
    element_api "${API}" ;
    exit $? ;
  fi

  if [ "${RESTART}" == 'yes' ] ; then
    ddev restart < /dev/null || exit 1 ;
    element_wait || exit 1 ;
    echo "Element ($(element_release)): served again at https://${PROJECT_NAME}.ddev.site" ;
  elif [ "${LOGS}" == 'yes' ] ; then
    ddev logs -s synapse --tail 100 < /dev/null ;
  elif [ "${COUNTS}" == 'yes' ] ; then
    element_counts || exit 1 ;
  else
    echo "${doc_name}/${PROJECT_NAME}: Element ($(element_release)) at https://${PROJECT_NAME}.ddev.site" ;
    if element_is_installed . ; then echo "Test settings: ${ELEMENT_STEPS_PACKAGE}" ; else echo "Test settings: none (build again with --install)" ; fi
    echo "Holds:" ;
    element_counts ;
  fi
  cd ${WORKSPACE_ROOT}/${doc_name};
}

# The step pack in the testing stack of an Element project. The core's testing_configure calls this in the project
# folder once webship-js is scaffolded and before the dependencies are installed; for a project that is not
# Element it changes nothing.
#
# It adds the pack to package.json, lists its step definitions in cucumber.js after webship-js's own, gives
# cucumber.js the tags that keep the pack's assertions that must fail out of a normal run, the users registry of the
# default accounts, the pack's settings, the console noise of the app, and the address of the app, and writes a first
# feature when the project has none of its own. Every part is skipped when it is already there, so a second run adds
# what the first missed and never resets a suite. The suite lives in tests/ of the project.
function testing_configure_element() {
  local project_path="$1";
  element_is_project "${project_path}" || return 0 ;
  if [ ! -f "${project_path}/cucumber.js" ] || [ ! -f "${project_path}/package.json" ] ; then
    echo "  Element: cucumber.js is not here yet — run the testing setup again once webship-js is scaffolded." ;
    return 1 ;
  fi

  echo "Adding the Element step pack (${ELEMENT_STEPS_PACKAGE} ${ELEMENT_STEPS_VERSION}).";
  local site_name ;
  site_name="$(sed -n 's/^name:[[:space:]]*"\{0,1\}\([A-Za-z0-9._-]*\)"\{0,1\}[[:space:]]*$/\1/p' "${project_path}/.ddev/config.yaml" | head -n 1)" ;

  python3 - "${project_path}" "${ELEMENT_STEPS_PACKAGE}" "${ELEMENT_STEPS_VERSION}" "https://${site_name:-${PROJECT_NAME}}.ddev.site" <<'PYEOF' || return 1
import json, re, sys

project, pack, version, address = sys.argv[1:5]

# package.json: the pack as a dev dependency, at the release line this plugin was proven on.
pkg_file = project + '/package.json'
pkg = json.load(open(pkg_file))
if pack not in pkg.get('dependencies', {}) and pack not in pkg.get('devDependencies', {}):
    pkg.setdefault('devDependencies', {})[pack] = version
    open(pkg_file, 'w').write(json.dumps(pkg, indent=2) + '\n')
    print('  package.json: %s %s' % (pack, version))

cucumber_file = project + '/cucumber.js'
src = open(cucumber_file).read()
before = src

if ('node_modules/%s/' % pack) not in src:
    line = "'node_modules/%s/tests/step-definitions/**/*.js'," % pack
    core = re.search(r"^([ \t]*)'node_modules/webship-js/tests/step-definitions/[^']*',.*$", src, re.M)
    opening = re.search(r"^([ \t]*)require:[ \t]*\[[ \t]*$", src, re.M)
    if core:
        src = src[:core.end()] + '\n' + core.group(1) + line + src[core.end():]
    elif opening:
        src = src[:opening.end()] + '\n' + opening.group(1) + '  ' + line + src[opening.end():]
    else:
        sys.exit("  cucumber.js has no require list this can add to. Add this line to it:\n    " + line)
    print('  cucumber.js: the step definitions of %s' % pack)

if not re.search(r"^[ \t]*tags:", src, re.M):
    default = re.search(r"^([ \t]*)default:[ \t]*\{[ \t]*$", src, re.M)
    if default:
        pad = default.group(1) + '  '
        block = [
            pad + "// The pack's assertions that must fail are no part of a normal run.",
            pad + "tags: process.env.CUCUMBER_TAGS || 'not @wip and not @must-fail',",
        ]
        src = src[:default.end()] + '\n' + '\n'.join(block) + src[default.end():]
        print('  cucumber.js: the tags that keep the assertions that must fail out of a normal run')

world = re.search(r"^([ \t]*)worldParameters:[ \t]*\{[ \t]*$", src, re.M)
if not world:
    sys.exit("  cucumber.js has no worldParameters block to add the pack's settings to.")
pad = world.group(1) + '  '
if not re.search(r"^[ \t]*users:[ \t]*\{", src, re.M):
    block = [
        pad + "// The users registry: a handle a scenario reads, the user name the sign-in page asks for, the workspace's",
        pad + "// shared test password and the display name the app shows (the default accounts: --add-users of the builder).",
        pad + "users: {",
        pad + "  alice: { username: 'alice', password: 'dD.123123ddd', name: 'Alice' },",
        pad + "  bob: { username: 'bob', password: 'dD.123123ddd', name: 'Bob' },",
        pad + "},",
    ]
    src = src[:world.end()] + '\n' + '\n'.join(block) + src[world.end():]
    print('  cucumber.js: the users registry (alice, bob)')
if not re.search(r"^[ \t]*chat:[ \t]*\{", src, re.M):
    block = [
        pad + "// The settings of the chat steps: how long a step looks for a notice that shows only sometimes, in ms",
        pad + "// (CHAT_NOTICE_WAIT wins); the homeserver's name is the host of launchUrl (CHAT_SERVER_NAME wins).",
        pad + "chat: { serverName: process.env.CHAT_SERVER_NAME || undefined, noticeWait: Number(process.env.CHAT_NOTICE_WAIT) || 1500 },",
    ]
    src = src[:world.end()] + '\n' + '\n'.join(block) + src[world.end():]
    print('  cucumber.js: the settings of the chat steps')

# The console noise of the app: a wrong password (403), what the homeserver does not have (404), its encryption setting
# up a new device, its warning about the browser.
noise = 'Failed to load resource|status of (401|403|404)|M_NOT_FOUND|crypto|Crypto|key backup|secret storage|unsupported|ToastStore|Permissions policy violation'
if noise not in src:
    js = re.search(r"^([ \t]*)javascript:[ \t]*\{(.*)\},[ \t]*$", src, re.M)
    if js and 'ignore:' not in js.group(2):
        line = re.sub(r"\s*\},[ \t]*$", ", ignore: '%s' }," % noise, js.group(0))
        src = src[:js.start()] + line + src[js.end():]
        print('  cucumber.js: the console noise of the app is ignored')
    elif not js:
        block = [
            pad + "// The app logs errors of its own that are not faults of a step (a wrong password, its encryption, the browser notice).",
            pad + "javascript: { mode: process.env.WEBSHIP_JS_ERROR_MODE || 'warn', levels: ['error'], ignore: '%s' }," % noise,
        ]
        src = src[:world.end()] + '\n' + '\n'.join(block) + src[world.end():]
        print('  cucumber.js: the console noise of the app is ignored')

# The address the suite opens when LAUNCH_URL is not set: the placeholder of the scaffold becomes the site's.
placeholder = "process.env.LAUNCH_URL || 'http://localhost:8080'"
if placeholder in src:
    src = src.replace(placeholder, "process.env.LAUNCH_URL || '%s'" % address)
    print('  cucumber.js: the address of the app (%s)' % address)

if src != before:
    open(cucumber_file, 'w').write(src)
PYEOF

  # A first feature, when the project has none for the app yet.
  local feature="${WORKSPACE_SCRIPTS}/plugins/element/site.feature" ;
  if [ -f "${feature}" ] && [ ! -f "${project_path}/tests/features/site.feature" ] ; then
    mkdir -p "${project_path}/tests/features" && cp "${feature}" "${project_path}/tests/features/site.feature" \
      && echo "  tests/features/site.feature: a first feature: signing in, a room, a message" ;
  fi
}
