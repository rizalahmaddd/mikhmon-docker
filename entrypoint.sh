#!/bin/sh
set -eu

DOCROOT="/var/www/html"
SRC="/opt/mikhmon-src"
DATA="/data"

mkdir -p "$DATA/sessions" "$DATA/img"

# Populate app files on first boot without overwriting user config stored on /data.
if [ -d "$SRC" ] && [ -n "$(ls -A "$SRC" 2>/dev/null || true)" ] && [ ! -f "$DOCROOT/index.php" ]; then
    cp -a "$SRC/." "$DOCROOT/"
fi

# Persist config directory across redeploys: v3 & ros7 use include/, v4 uses config/.
CONFIG_DIR=""
for candidate in include config; do
    if [ -d "$DOCROOT/$candidate" ] && [ ! -L "$DOCROOT/$candidate" ]; then
        mkdir -p "$DATA/$candidate"
        if [ ! -f "$DATA/$candidate/config.php" ]; then
            cp -rn "$DOCROOT/$candidate/." "$DATA/$candidate/" 2>/dev/null || true
        fi
        rm -rf "$DOCROOT/$candidate"
        ln -s "$DATA/$candidate" "$DOCROOT/$candidate"
    fi
    if [ -f "$DATA/$candidate/config.php" ] && [ -z "$CONFIG_DIR" ]; then
        CONFIG_DIR="$DATA/$candidate"
    fi
done

# Persist custom voucher/logo images when present.
if [ -d "$DOCROOT/img" ] && [ ! -L "$DOCROOT/img" ]; then
    cp -rn "$DOCROOT/img/." "$DATA/img/" 2>/dev/null || true
    rm -rf "$DOCROOT/img"
    ln -s "$DATA/img" "$DOCROOT/img"
fi

# Seed admin credentials from env injected by JagoTunnel (never leave default mikhmon/1234).
if [ -n "${MIKHMON_USER:-}" ] && [ -n "${MIKHMON_PASS:-}" ] && [ -n "$CONFIG_DIR" ] && [ ! -f "$DATA/.jt_seeded" ]; then
    CONFIG_FILE="$CONFIG_DIR/config.php"
    php -- "$CONFIG_FILE" "$MIKHMON_USER" "$MIKHMON_PASS" <<'PHPEOF'
<?php
$file = $argv[1];
$user = $argv[2];
$pass = $argv[3];

// Exact Mikhmon encrypt($string, $key=128) algorithm used by v3, v4, and ros7.
$key = "128";
$enc = "";
for ($i = 0, $k = strlen($pass); $i < $k; $i++) {
    $char = substr($pass, $i, 1);
    $keychar = substr($key, ($i % strlen($key)) - 1, 1);
    $enc .= chr(ord($char) + ord($keychar));
}
$encoded = base64_encode($enc);

$raw = file_get_contents($file);
if ($raw === false) {
    fwrite(STDERR, "mikhmon-entrypoint: cannot read $file\n");
    exit(1);
}
$uEnc = addslashes($user);
$pEnc = addslashes($encoded);
$replacement = "\$data['mikhmon'] = array('1'=>'mikhmon<|<{$uEnc}','mikhmon>|>{$pEnc}');";
$updated = preg_replace('/\$data\[\'mikhmon\'\]\s*=\s*array\s*\([^;]+;/s', $replacement, $raw, 1, $count);
if ($count !== 1 || $updated === null) {
    fwrite(STDERR, "mikhmon-entrypoint: warning: failed to patch mikhmon credentials in $file\n");
    exit(1);
}
file_put_contents($file, $updated);
PHPEOF
    touch "$DATA/.jt_seeded"
fi

chown -R www-data:www-data "$DATA" "$DOCROOT" 2>/dev/null || true

exec "$@"
