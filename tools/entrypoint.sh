#!/bin/bash
# Lance la commande demandée dans le dépôt monté sur /srv-dev, puis rend au
# propriétaire du dépôt les fichiers créés en root (utile sous Linux, sans effet
# sous Docker Desktop qui gère lui-même les droits).
"$@"
status=$?
if [ -n "$HOST_UID" ] && [ "$HOST_UID" != "0" ]; then
    find /srv-dev -xdev -user 0 -not -path '*/node_modules/*' \
        -exec chown -h "$HOST_UID:${HOST_GID:-$HOST_UID}" {} + 2>/dev/null
fi
exit $status
