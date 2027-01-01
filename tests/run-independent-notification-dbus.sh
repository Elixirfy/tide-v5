#!/bin/sh
set -eu
root=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
work=$(mktemp -d /tmp/tide-private-dbus.XXXXXX)
trap 'rm -rf -- "$work"' EXIT
chmod 700 "$work"
cat > "$work/session.conf" <<EOF
<busconfig>
  <type>session</type>
  <listen>unix:path=$work/bus</listen>
  <auth>EXTERNAL</auth>
  <policy context="default">
    <allow send_destination="*"/>
    <allow receive_sender="*"/>
    <allow own="*"/>
  </policy>
</busconfig>
EOF
unset DBUS_SESSION_BUS_ADDRESS DBUS_SESSION_BUS_PID DBUS_STARTER_ADDRESS DBUS_STARTER_BUS_TYPE
export TIDE_TEST_PRIVATE_BUS_PATH="$work/bus"
dbus-run-session --config-file="$work/session.conf" -- /usr/bin/python3 "$root/test_independent_notification_dbus.py"
