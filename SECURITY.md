# Security policy

**Reporting:** please use GitHub's private vulnerability reporting
(*Security → Report a vulnerability*), not a public issue.

## Design
- Read-only checks; the only writes are the report files you request.
- The configuration file is parsed, never executed.
- Reports are created with owner-only permissions (`prom` output is 0644 for node_exporter).
- `--serve` listens on 127.0.0.1 only and publishes only the dashboard. Use an SSH tunnel.
- `--webhook` is opt-in and sends host name, status, score and failing check titles.

## Operator advice
Reports describe the weaknesses of a server: do not publish them or commit them to Git.
When running as root, use a report directory that only root can write
(for example `/var/lib/healthcheck`), and keep the installed program root-owned.
