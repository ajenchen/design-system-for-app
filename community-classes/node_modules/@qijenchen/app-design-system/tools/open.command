#!/bin/bash
# Shows the finished Storybook in the folder "site" beside this file, only to this computer. For a Mac without Node.js: the
# web server that is part of macOS does it. Windows has open.cmd, and Node.js serve.mjs.
set -euo pipefail
cd "$(dirname "$0")"
address=http://localhost:6106/
[ -x /usr/sbin/httpd ] || { echo "This macOS has no web server any more. With Node.js: node serve.mjs"; exit 1; }
! curl -so /dev/null "$address" || { echo "Something is open at $address already. Close that window first."; exit 1; }
work=$(mktemp -d)
server=
# Closing the window tells the server as well, which then starts again and does not listen until it has.
leave() {
  for _ in $(seq 50); do
    [ -n "$server" ] || break
    kill $server 2> /dev/null || break
    sleep 0.1
  done
  rm -rf "$work"
}
trap leave EXIT
trap exit HUP INT TERM
cat > "$work/httpd.conf" << END
ServerRoot "$work"
ServerName localhost
Listen 127.0.0.1:6106
PidFile "$work/pid"
ErrorLog "$work/errors"
Mutex file:$work default
LoadModule mpm_prefork_module /usr/libexec/apache2/mod_mpm_prefork.so
LoadModule unixd_module /usr/libexec/apache2/mod_unixd.so
LoadModule authz_core_module /usr/libexec/apache2/mod_authz_core.so
LoadModule mime_module /usr/libexec/apache2/mod_mime.so
LoadModule dir_module /usr/libexec/apache2/mod_dir.so
TypesConfig /dev/null
AddType text/html .html
AddType text/javascript .js
AddType text/css .css
AddType application/json .json
AddType image/png .png
AddType image/webp .webp
AddType image/svg+xml .svg
AddType font/woff2 .woff2
DocumentRoot "$PWD/site"
DirectoryIndex index.html
END
/usr/sbin/httpd -f "$work/httpd.conf" -DFOREGROUND &
server=$!
for _ in $(seq 50); do
  ! curl -sfo "$work/first" "$address" || break
  kill -0 $server 2> /dev/null || { cat "$work/errors" 2> /dev/null; exit 1; }
  sleep 0.2
done
echo "Storybook: $address"
echo "Closing this window stops it."
open "$address"
wait $server
