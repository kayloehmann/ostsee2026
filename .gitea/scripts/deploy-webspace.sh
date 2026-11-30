#!/usr/bin/env bash
set -euo pipefail

[[ ${DEPLOY_ENABLED:-} == true ]] || { echo '::error::Webspace-Deployment ist deaktiviert.'; exit 1; }
url=${DEPLOY_URL:-}
url=${url%/}
if [[ ${DEPLOY_PATH:-} != '/home/web/ostsee2026/' || $url != 'https://ostsee2026.kayloehmann.de' ]]; then
  echo '::error::DEPLOY_PATH oder DEPLOY_URL entspricht nicht der vorgesehenen Website.'
  exit 1
fi
if [[ ! ${DEPLOY_SHA:-} =~ ^[0-9a-f]{40}$ ||
      ! ${DEPLOY_HOST:-} =~ ^[A-Za-z0-9][A-Za-z0-9.-]*$ ||
      ! ${DEPLOY_USER:-} =~ ^[A-Za-z0-9_][A-Za-z0-9_.-]*$ ||
      -z ${DEPLOY_SSH_KEY:-} || -z ${SSH_KNOWN_HOSTS:-} ]]; then
  echo '::error::Deploy-Revision, SSH-Zugang oder bestätigter Hostschlüssel fehlt.'
  exit 1
fi

work=$(mktemp -d /tmp/webspace-deploy.XXXXXX)
trap 'rm -rf -- "$work"' EXIT
key="$work/id_ed25519"
known_hosts="$work/known_hosts"
(umask 077; printf '%s\n' "$DEPLOY_SSH_KEY" > "$key")
(umask 077; printf '%s\n' "$SSH_KNOWN_HOSTS" > "$known_hosts")
unset DEPLOY_SSH_KEY SSH_KNOWN_HOSTS
if ! ssh-keygen -F "$DEPLOY_HOST" -f "$known_hosts" >/dev/null 2>&1; then
  echo '::error::SSH_KNOWN_HOSTS enthält keinen Eintrag für den Webspace.'
  exit 1
fi

ssh_options=(-i "$key" -o BatchMode=yes -o IdentitiesOnly=yes -o StrictHostKeyChecking=yes
  -o "UserKnownHostsFile=$known_hosts" -o GlobalKnownHostsFile=/dev/null -o ConnectTimeout=15)
destination="$DEPLOY_USER@$DEPLOY_HOST"

ssh "${ssh_options[@]}" "$destination" bash -s -- "$DEPLOY_SHA" <<'REMOTE'
set -euo pipefail

target=/home/web/ostsee2026
backup_dir="$HOME/.deploy-backups"
backup="$backup_dir/ostsee2026-pre-$1.tar.gz"
mkdir -p "$backup_dir" "$target"
if [ ! -e "$backup" ]; then
  temporary=$(mktemp "$backup_dir/.ostsee2026-pre-$1.XXXXXX")
  trap 'rm -f -- "$temporary"' EXIT
  tar -C "$target" -czf "$temporary" .
  chmod 600 "$temporary"
  mv -- "$temporary" "$backup"
fi
test -s "$backup"
echo "Pre-Deploy-Backup: $backup"
REMOTE

rsync -avz --delete \
  --rsh "ssh ${ssh_options[*]}" \
  dist/ "$destination:$DEPLOY_PATH"

ssh "${ssh_options[@]}" "$destination" 'bash -s' <<'REMOTE'
set -euo pipefail

webroot=/home/web
ht="$webroot/.htaccess"
replacement=$(mktemp "$webroot/.htaccess.ostsee2026.XXXXXX")
trap 'rm -f -- "$replacement"' EXIT
mode=0644
if [[ -f "$ht" ]]; then
  mode=$(stat -c '%a' "$ht" 2>/dev/null || stat -f '%Lp' "$ht")
  awk '
    /^# >>> ostsee2026[.]kayloehmann[.]de([[:space:]]|$)/ {
      if (inside) exit 1
      inside = 1
      next
    }
    /^# <<< ostsee2026[.]kayloehmann[.]de([[:space:]]|$)/ {
      if (!inside) exit 1
      inside = 0
      next
    }
    !inside { print }
    END { if (inside) exit 1 }
  ' "$ht" > "$replacement"
fi
cat >> "$replacement" <<'RULES'
# >>> ostsee2026.kayloehmann.de -> /ostsee2026/  (auto-managed by deploy-webspace.yaml)
<IfModule mod_rewrite.c>
    RewriteEngine On
    RewriteCond %{HTTP_HOST} ^ostsee2026\.kayloehmann\.de$ [NC]
    RewriteCond %{REQUEST_URI} !^/ostsee2026/ [NC]
    RewriteRule ^(.*)$ /ostsee2026/$1 [L]
</IfModule>
# <<< ostsee2026.kayloehmann.de
RULES
chmod "$mode" "$replacement"
mv -- "$replacement" "$ht"
REMOTE

sleep 2
de="$work/de.html"
en="$work/en.html"
curl --fail --silent --show-error "$url/de/" -o "$de"
curl --fail --silent --show-error "$url/en/" -o "$en"
grep -Fq '<title>Ostsee 2026 — Timmendorfer Strand</title>' "$de"
grep -Fq '<title>Baltic Sea 2026 — Timmendorfer Strand</title>' "$en"
grep -Fq 'Störtebeker Festspiele' "$de"
curl --fail --silent --show-error "$url/images/timmendorfer-strand.jpg" -o /dev/null
echo "Bilinguale Ostsee-Seite, Karte und Reiseziele sind live."
