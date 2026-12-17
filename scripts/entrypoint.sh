#!/usr/bin/env bash
set -euo pipefail

PUB_ROOT="${PUBLICATIONS_DIR:-/publications}"
CONF_DIR="/usr/local/apache2/conf/1c-publications"

mkdir -p "$CONF_DIR"
rm -f "${CONF_DIR}"/*.conf

shopt -s nullglob
vrd_files=("${PUB_ROOT}"/*/default.vrd)
shopt -u nullglob

if [[ ${#vrd_files[@]} -eq 0 ]]; then
    echo "[entrypoint] Warning: no */default.vrd found in ${PUB_ROOT}" >&2
else
    for vrd_path in "${vrd_files[@]}"; do
        pub_dir="$(dirname "$vrd_path")"
        name="$(basename "$pub_dir")"
        conf_file="${CONF_DIR}/${name}.conf"

        if [[ -f "${pub_dir}/apache.conf" ]]; then
            cp "${pub_dir}/apache.conf" "$conf_file"
            echo "[entrypoint] Using custom apache.conf for ${name}"
            continue
        fi

        base_url="$(grep -oE 'base=["'\''][^"'\'']+["'\'']' "$vrd_path" | head -n 1 | sed -E 's/^base=["'\''](.*)["'\'']$/\1/' || true)"
        if [[ -z "$base_url" ]]; then
            base_url="/${name}"
        fi

        if [[ "$base_url" != /* ]]; then
            base_url="/${base_url}"
        fi
        if [[ "$base_url" != "/" ]]; then
            base_url="${base_url%/}"
        fi

        cat > "$conf_file" <<EOF
# Auto-generated from ${vrd_path}
Alias "${base_url}" "${pub_dir}/"
<Directory "${pub_dir}/">
    AllowOverride All
    Options None
    Require all granted
    SetHandler 1c-application
    ManagedApplicationDescriptor "${vrd_path}"
</Directory>
EOF
        echo "[entrypoint] Published ${base_url} -> ${vrd_path}"
    done
fi

httpd -t
exec httpd-foreground "$@"
