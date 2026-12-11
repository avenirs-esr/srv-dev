#!/bin/sh
# Registered services: CAS does not evaluate placeholders in clientId / clientSecret, so each
# etc/cas/services/*.json.template is turned into its .json at startup, ${VAR} replaced by the
# value of the environment variable (the secrets stay out of the image).
set -e
for template in /etc/cas/services/*.json.template; do
    [ -f "$template" ] || continue
    awk '{
        line = $0; out = ""
        while (match(line, /\$\{[A-Za-z_][A-Za-z0-9_]*\}/)) {
            name = substr(line, RSTART + 2, RLENGTH - 3)
            if (!(name in ENVIRON) || ENVIRON[name] == "") { print "Missing environment variable " name > "/dev/stderr"; exit 1 }
            out = out substr(line, 1, RSTART - 1) ENVIRON[name]
            line = substr(line, RSTART + RLENGTH)
        }
        print out line
    }' "$template" > "${template%.template}"
done
exec java -server -jar /cas-overlay/cas.war "$@"
