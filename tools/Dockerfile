# Outils de srv-dev : les scripts bash du bootstrap tournent ici, et non sur le
# poste. Le poste n'a besoin que de Docker et de Node (lancé par npm), quel que
# soit son système : Windows (PowerShell, cmd, Git Bash), macOS ou Linux.
FROM alpine:3.22

# GNU coreutils/sed/grep : les scripts utilisent leur syntaxe (ex. sed -i sans
# argument), différente de celle de macOS.
RUN apk add --no-cache \
      bash coreutils sed grep gawk findutils diffutils util-linux \
      openssl curl jq git tar gzip \
      openjdk21-jre-headless \
      docker-cli docker-cli-compose \
 && git config --system --add safe.directory '*' \
 && git config --system url."https://github.com/".insteadOf "git@github.com:"

# - openjdk : scripts/jasypt (déchiffrement des valeurs ENC() du bootstrap).
# - git en https : le conteneur n'a pas les clés ssh du poste ; les sous-modules
#   sont publics, un fetch en lecture n'a pas besoin d'authentification.

# Les scripts historiques appellent sudo ; dans le conteneur on est déjà root.
RUN printf '#!/bin/sh\nexec "$@"\n' > /usr/local/bin/sudo && chmod +x /usr/local/bin/sudo

COPY entrypoint.sh /usr/local/bin/srv-dev-entrypoint
RUN chmod +x /usr/local/bin/srv-dev-entrypoint

WORKDIR /srv-dev
ENTRYPOINT ["srv-dev-entrypoint"]
CMD ["bash"]
