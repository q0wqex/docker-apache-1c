#!/usr/bin/env bash
set -euo pipefail

DIST_DIR="/tmp/dist"
UNPACK_DIR="/tmp/unpacked"
RUNTIME_OUT="/opt/1c-runtime"

mkdir -p "$DIST_DIR" "$UNPACK_DIR" "$RUNTIME_OUT"

if [[ -n "${ONEC_DIST_URL:-}" ]]; then
    url_clean="${ONEC_DIST_URL%%\?*}"
    filename="$(basename "$url_clean")"
    if [[ -z "$filename" || "$filename" == "/" ]]; then
        filename="onec-dist.tar.gz"
    fi
    echo "[install-1c] Downloading distribution from ONEC_DIST_URL -> ${DIST_DIR}/${filename}"
    curl -fsSL "$ONEC_DIST_URL" -o "${DIST_DIR}/${filename}"
fi

dist_file="$(find "$DIST_DIR" -maxdepth 1 -type f ! -name '.gitkeep' | head -n 1 || true)"
if [[ -z "$dist_file" ]]; then
    echo "[install-1c] ERROR: No distribution file found in ${DIST_DIR}." >&2
    echo "[install-1c] Provide ONEC_DIST_FILE (e.g. dist/server64_8_3_25_1394.tar.gz) or ONEC_DIST_URL." >&2
    exit 1
fi

echo "[install-1c] Using distribution file: ${dist_file}"

case "$dist_file" in
    *.tar.gz|*.tgz)
        tar -xzf "$dist_file" -C "$UNPACK_DIR"
        ;;
    *.tar.bz2)
        tar -xjf "$dist_file" -C "$UNPACK_DIR"
        ;;
    *.zip)
        unzip -q "$dist_file" -d "$UNPACK_DIR"
        ;;
    *.run|*.deb)
        cp -a "$dist_file" "$UNPACK_DIR/"
        ;;
    *)
        echo "[install-1c] ERROR: Unsupported archive/installer format: ${dist_file}" >&2
        exit 1
        ;;
esac

run_file="$(find "$UNPACK_DIR" -type f -name '*x86_64*.run' | head -n 1 || true)"
if [[ -z "$run_file" ]]; then
    run_file="$(find "$UNPACK_DIR" -type f -name '*.run' | head -n 1 || true)"
fi

if [[ -n "$run_file" ]]; then
    echo "[install-1c] Detected modern .run installer: ${run_file}"
    chmod +x "$run_file"
    help_text="$("$run_file" --help 2>&1 || true)"

    candidates=(
        server
        server_admin
        client_full
        client_thin
        client_thin_fib
        client_full_fib
        config_storage_server
        integrity_monitoring
        liberica_jre
        additional_admin_functions
        crs
        ras
    )

    disable_list=()
    for comp in "${candidates[@]}"; do
        if echo "$help_text" | grep -qw "$comp"; then
            disable_list+=("$comp")
        fi
    done

    if [[ ${#disable_list[@]} -gt 0 ]]; then
        disable_csv="$(IFS=,; echo "${disable_list[*]}")"
        echo "[install-1c] Installing ws component (disabling: ${disable_csv})"
        "$run_file" --mode unattended --enable-components ws --disable-components "$disable_csv"
    else
        echo "[install-1c] Installing ws component"
        "$run_file" --mode unattended --enable-components ws
    fi
else
    mapfile -t deb_files < <(find "$UNPACK_DIR" -type f -name '*.deb' \( -name '*common*.deb' -o -name '*ws*.deb' \) ! -name '*server*' ! -name '*client*' ! -name '*crs*' | sort)
    if [[ ${#deb_files[@]} -eq 0 ]]; then
        echo "[install-1c] ERROR: Neither .run installer nor legacy common/ws .deb packages found in ${UNPACK_DIR}." >&2
        exit 1
    fi
    echo "[install-1c] Detected legacy .deb packages:"
    for deb in "${deb_files[@]}"; do
        echo "  - $(basename "$deb")"
        dpkg-deb -x "$deb" /
    done
fi

wsap_path="$(find /opt -name wsap24.so -print -quit 2>/dev/null || true)"
if [[ -z "$wsap_path" ]]; then
    echo "[install-1c] ERROR: wsap24.so was not found under /opt after installation." >&2
    exit 1
fi

wsap_dir="$(dirname "$wsap_path")"
echo "[install-1c] Found wsap24.so at: ${wsap_path}"

if [[ -d /opt/1cv8 ]]; then
    cp -a /opt/1cv8 "$RUNTIME_OUT/"
fi
if [[ -d /opt/1C ]]; then
    cp -a /opt/1C "$RUNTIME_OUT/"
fi

mkdir -p "${RUNTIME_OUT}/1cv8"
ln -sfn "$wsap_dir" "${RUNTIME_OUT}/1cv8/current"
echo "[install-1c] Created symlink /opt/1cv8/current -> ${wsap_dir}"
