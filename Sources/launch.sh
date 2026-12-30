set -eu
umask 077
cd /
d=$(/usr/bin/mktemp -d /private/tmp/ChargeLeafControl.XXXXXXXX)
cleanup() {
  /bin/rm -f "$d/control"
  /bin/rmdir "$d"
}
trap cleanup EXIT
/usr/bin/head -c 1048576 < "$1" > "$d/control"
digest=$(/usr/bin/openssl dgst -sha256 -r < "$d/control")
test "${digest%% *}" = "$2" || exit 77
/bin/chmod 500 "$d/control"
(
  trap cleanup EXIT
  "$d/control" "$3" "$4" "$5"
) </dev/null >/dev/null 2>&1 &
trap - EXIT
