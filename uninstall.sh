#!/system/bin/sh

MODDIR="${0%/*}"
sh "${MODDIR}/rules.sh" disable >/dev/null 2>&1 || true
