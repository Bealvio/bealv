#!/usr/bin/env bash
# Tells RPCU Party which Jellyfin account belongs to which Zitadel user. Run it
# after someone signed in to Jellyfin for the first time; repeating it is safe.
#
# Party's plugin only reads the links of the "Jellyfin Security" plugin (Zitadel
# user ID). Bealv signs in with the SSO plugin, which links by login name. This
# reads those links, finds each ID in Zitadel's database and writes the files the
# Party plugin expects. It changes nothing in Zitadel or in the SSO plugin.
set -euo pipefail
context=${1:-bealv/kubernetes-admin@bealv-4c2fn}
issuer=https://zitadel.bealv.io
k() { kubectl --context "$context" --request-timeout=30s "$@"; }

# <login name>\t<Jellyfin user ID>
links=$(k -n jellyfin exec deploy/jellyfin -c jellyfin -- \
  cat /config/plugins/configurations/SSO-Auth.xml |
  sed -n '/<CanonicalLinks>/,/<\/CanonicalLinks>/p' |
  sed -nE 's:.*<string>(.*)</string>.*:\1:p; s:.*<guid>(.*)</guid>.*:\1:p' | paste - -)

# <login name>\t<Zitadel user ID>
primary=$(k -n zitadel get cluster.postgresql.cnpg.io zitadel-postgres -o jsonpath='{.status.currentPrimary}')
users=$(k -n zitadel exec "$primary" -c postgres -- psql -d postgres -AtF $'\t' -v ON_ERROR_STOP=1 -c \
  'select login_name, user_id from projections.login_names3 where is_primary')

files=
while IFS=$'\t' read -r name account; do
  subject=$(awk -F'\t' -v n="$name" '$1 == n { print $2 }' <<<"$users")
  if [[ ! $subject =~ ^[0-9]+$ || ! $account =~ ^[0-9a-fA-F-]{36}$ ]]; then
    echo "skipped, no Zitadel user with this login name: $name" >&2
    continue
  fi
  echo "linked: $name"
  files+="$account $subject"$'\n'
done <<<"$links"
[[ -n $files ]] || { echo "nothing to link" >&2 && exit 1; }

# shellcheck disable=SC2016 # expanded in the container
printf '%s' "$files" | k -n jellyfin exec -i deploy/jellyfin -c jellyfin -- sh -euc '
  dir=/config/plugins/configurations/TwoFactorAuth/users
  mkdir -p "$dir"
  while read -r account subject; do
    printf "{\"SsoLinks\":[{\"Issuer\":\"%s\",\"Subject\":\"%s\"}]}\n" "$1" "$subject" >"$dir/.new"
    mv "$dir/.new" "$dir/$account.json"
  done' sh "$issuer"
