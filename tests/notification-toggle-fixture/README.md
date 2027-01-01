# Notification preview preference QA

These independent fixtures use the actual Quickshell QML service and preference helper with a synthetic worker. They never contact a desktop notification bus, write Noctalia settings, or display real notification content. Native Wayland/compositor behavior is not claimed.

From any checkout, supply the production source root plus an output directory outside tracked files. `QS_BIN` can point to a matching installed Quickshell executable or a test runtime.

```sh
work=$(mktemp -d)
QS_BIN=qs ./run-service-toggle.sh /path/to/tide-project "$work/service"
QS_BIN=qs ./run-preference.sh /path/to/tide-project "$work/preference"
```

Service: 16 assertions, three fresh worker generations (actual start/term/exit markers), disable clears current content/lease immediately, old-generation late packets/backlog rejected, explicit Control Center keeps precedence, disabled service never starts after stored off. Durability: 23 fresh process cases, strict bool only under private state dir; persisted off/on and rapid final write; malformed/no newline/oversize, Config hard-off, symlink/hardlink/FIFO/directory/parent symlink fail closed, no linked target modification, unsafe save reports failure. Actual fixture worker log remains empty for disabled startup. No performance measurements.
