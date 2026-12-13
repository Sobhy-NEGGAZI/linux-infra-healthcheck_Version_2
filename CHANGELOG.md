# Changelog

## 2.0.0
### Added
- 14 modules, thresholds, health score, Nagios-compatible exit codes
- Colored terminal view with gauges and score trend; English / French
- Web dashboard with history, timeline, changes and filters
- JSON, CSV, Markdown and Prometheus outputs; webhook alerts
- Installer, systemd timer, tests, CI

### Fixed (compared with the 1.0 script)
- Failed systemd units are now counted (`systemctl --failed` exits 0 even with failures)
- `df -x` and `uptime -p` are GNU-only: portable replacements
- `/etc/os-release` is parsed instead of sourced
- Missing tools or permissions are reported as `SKIP`
