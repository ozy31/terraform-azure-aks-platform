#!/usr/bin/env bash
# Create the app identity's database user (terraform/modules/secretless-app).
#
#   hack/sql-grant.sh <server-fqdn> <database> <identity-name>
#
# Values come from the module outputs `sql` and `identity`. Needs go-sqlcmd
# and an Entra login that is a member of the server's admin group
# (az login, or the pipeline's federated identity). The server has public
# access disabled, so run this from inside the VNet: a self-hosted runner or
# a jump host that resolves privatelink.database.windows.net.
set -euo pipefail

if [ "$#" -ne 3 ]; then
  echo "usage: $0 <server-fqdn> <database> <identity-name>" >&2
  exit 2
fi

server=$1
database=$2
identity=$3
script="$(cd "$(dirname "$0")/.." && pwd)/terraform/modules/secretless-app/sql/grant-app-user.sql"

command -v sqlcmd >/dev/null || { echo "go-sqlcmd is required: https://github.com/microsoft/go-sqlcmd" >&2; exit 1; }

# A public answer here means the private DNS zone is not linked to this
# network, and the connection would fail anyway with public access disabled.
if command -v dig >/dev/null; then
  ip=$(dig +short "$server" | tail -n1)
  case "$ip" in
    10.* | 172.1[6-9].* | 172.2[0-9].* | 172.3[01].* | 192.168.*) ;;
    *) echo "warning: $server resolves to '$ip', not a private address" >&2 ;;
  esac
fi

sqlcmd -S "tcp:${server},1433" -d "$database" \
  --authentication-method ActiveDirectoryDefault \
  -b -v APP_IDENTITY="$identity" -i "$script"
