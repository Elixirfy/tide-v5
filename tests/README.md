# Test harnesses

See [island-test-release](../.agents/skills/island-test-release/SKILL.md)
for commands, test scope, source packaging and real-session acceptance.
`VERIFICATION.md` records the measured results and known limits.

Test-only fake CLIs under `bin/`, `scheme-bin/` and
`notification-fixture/` must not be put on production PATH or copied
over real services. Input/visual fixtures are synthetic role
values, not a real desktop/hardware capture.
