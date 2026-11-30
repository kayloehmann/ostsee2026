# Webspace-Deployment

Der [Gitea-Workflow](.gitea/workflows/deploy-webspace.yaml) veröffentlicht
bei Pushes auf `master` und bei manuellem Start für den dort gewählten Ref.
Der Deploy startet, sobald `DEPLOY_ENABLED` auf `true` gesetzt ist.

| Typ | Name | Wert |
| --- | --- | --- |
| Secret | `DEPLOY_HOST` | SSH-Hostname des Webspace |
| Secret | `DEPLOY_USER` | SSH-Benutzer des Webspace |
| Secret | `DEPLOY_SSH_KEY` | Privater SSH-Schlüssel des Deploy-Benutzers |
| Secret | `SSH_KNOWN_HOSTS` | Über einen vertrauenswürdigen Kanal bestätigter `known_hosts`-Eintrag für `DEPLOY_HOST` |
| Variable | `DEPLOY_PATH` | `/home/web/ostsee2026/` |
| Variable | `DEPLOY_URL` | `https://ostsee2026.kayloehmann.de` |
| Variable | `DEPLOY_ENABLED` | `true` nach Einrichtung der Zugangsdaten |

Der Deploy prüft den Astro-Build, sichert den Zielordner vor rsync und aktualisiert den Rewrite-Block für die Subdomain. Die Smoke-Tests prüfen beide Sprachfassungen und das Titelbild.

Zum Pausieren `DEPLOY_ENABLED` auf `false` setzen.
