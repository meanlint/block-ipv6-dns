#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")" && pwd)"
OUT_ZIP="${1:-${ROOT_DIR}/block_ipv6_dns.zip}"

FILES=(
  "META-INF/com/google/android/update-binary"
  "META-INF/com/google/android/updater-script"
  "module.prop"
  "config.sh"
  "rules.sh"
  "service.sh"
  "action.sh"
  "customize.sh"
  "uninstall.sh"
  "LICENSE"
)

# 语法校验
for f in config.sh rules.sh service.sh action.sh customize.sh uninstall.sh META-INF/com/google/android/update-binary; do
  sh -n "${ROOT_DIR}/${f}"
done

chmod 0755 \
  "${ROOT_DIR}/service.sh" \
  "${ROOT_DIR}/action.sh" \
  "${ROOT_DIR}/rules.sh" \
  "${ROOT_DIR}/uninstall.sh" \
  "${ROOT_DIR}/customize.sh" \
  "${ROOT_DIR}/META-INF/com/google/android/update-binary"
chmod 0644 \
  "${ROOT_DIR}/module.prop" \
  "${ROOT_DIR}/config.sh" \
  "${ROOT_DIR}/LICENSE" \
  "${ROOT_DIR}/META-INF/com/google/android/updater-script"

rm -f "${OUT_ZIP}"

if command -v zip >/dev/null 2>&1; then
  (cd "${ROOT_DIR}" && zip -9 "${OUT_ZIP}" "${FILES[@]}")
else
  python3 - "${ROOT_DIR}" "${OUT_ZIP}" "${FILES[@]}" <<'EOF'
import os, stat, sys, zipfile

root_dir, out_zip, *files = sys.argv[1:]
with zipfile.ZipFile(out_zip, "w", compression=zipfile.ZIP_DEFLATED, compresslevel=9) as zf:
    for rel_path in files:
        full_path = os.path.join(root_dir, rel_path)
        st = os.stat(full_path)
        info = zipfile.ZipInfo(rel_path)
        info.compress_type = zipfile.ZIP_DEFLATED
        info.create_system = 3
        info.external_attr = (stat.S_IMODE(st.st_mode) | stat.S_IFREG) << 16
        with open(full_path, "rb") as fp:
            data = fp.read()
            assert b"\r\n" not in data, f"CRLF found in {rel_path}"
            zf.writestr(info, data)
EOF
fi

echo "Built: ${OUT_ZIP}"
