#!/bin/sh
# Apply the MR80X v2 overclock experiment to an OpenWrt source tree.
# Usage: ./apply.sh /path/to/openwrt
set -e
T=${1:?usage: $0 /path/to/openwrt}
D=$(cd "$(dirname "$0")" && pwd)
Q=$T/target/linux/qualcommax
DTS=$Q/dts/ipq5018-mr80x-v2.dts
[ -f "$DTS" ] || { echo "no $DTS (needs OpenWrt main with the MR80X v2 port)"; exit 1; }
[ -d "$Q/patches-6.18" ] || { echo "no $Q/patches-6.18 (patches are for kernel 6.18)"; exit 1; }
cp "$D"/patches/*.patch "$Q/patches-6.18/"
grep -q 'EXPERIMENTAL overclock' "$DTS" || { echo; cat "$D/dts/mr80x-v2-turbo-opp.dtsi-block"; } >> "$DTS"
mkdir -p "$Q/ipq50xx/base-files/usr/sbin"
cp "$D/files/usr/sbin/mr80x-oc" "$Q/ipq50xx/base-files/usr/sbin/"
chmod +x "$Q/ipq50xx/base-files/usr/sbin/mr80x-oc"
echo "done. Next: make menuconfig (Qualcomm Atheros 802.11ax WiSoC-s, IPQ50xx, Mercusys MR80X v2),"
echo "optionally CONFIG_KERNEL_PERF_EVENTS=y + CONFIG_PACKAGE_perf=y for real-GHz readings, then make."
