# 🩺 linux-infra-healthcheck

```bash
# ==============================================
#  Project : linux-infra-healthcheck  v2.0.0
#  Author  : Sobhy NEGGAZI
#  GitHub  : https://github.com/Sobhy-NEGGAZI
#  License : MIT
# ==============================================
```

[Français](README.fr.md) · **English**

**One read-only command that tells you how healthy and how exposed a Linux server is.**
Pure Bash (≥ 4), no agent, no dependency to install for the audit.

![Terminal view](docs/terminal.png)
![Web dashboard](docs/dashboard.png)

## Quick start

```bash
git clone https://github.com/Sobhy-NEGGAZI/linux-infra-healthcheck_Version_2.git
cd linux-infra-healthcheck_Version_2
sudo ./bin/healthcheck            # terminal audit
sudo ./bin/healthcheck --web      # + HTML dashboard in ./reports/index.html
```
Without root the audit still runs; checks that need privileges show `SKIP`.

Install system-wide with an hourly systemd timer: `sudo ./install.sh --timer`
(dashboard in `/var/lib/healthcheck/index.html`).

## What is checked

| Module | Checks |
|---|---|
| `system` | OS, kernel, uptime, virtualisation, reboot required |
| `cpu` | usage, load per core |
| `memory` | RAM, swap |
| `disk` | space, inodes, read-only mounts |
| `processes` | zombies, top CPU / memory, file descriptors |
| `services` | failed units, required services (systemd, OpenRC, SysV) |
| `network` | default route, DNS, exposed ports, interface errors |
| `security` | SSH settings, UID 0, empty passwords, firewall, SELinux/AppArmor, world-writable files, failed logins |
| `updates` | pending updates (apt, dnf, zypper, apk, pacman, pkg), from the local cache |
| `logs` | journal errors, out-of-memory kills |
| `time` | NTP synchronisation |
| `certs` | TLS certificate expiry |
| `containers` | unhealthy Docker / Podman containers |
| `backup` | backup freshness |

## Usage

```bash
healthcheck -q                               # problems only
healthcheck -m disk,memory,services          # selected modules
healthcheck --lang fr                        # French
healthcheck --watch 10                       # live view
healthcheck -f json -o report.json           # also: csv, md, prom
sudo healthcheck --web --serve 8080          # dashboard on 127.0.0.1
healthcheck --webhook "$WEBHOOK_URL"         # Slack / Mattermost / Discord alert
```

Remote view through SSH: `ssh -L 8080:127.0.0.1:8080 admin@server`.

**Exit status:** `0` OK · `1` warning · `2` critical · `3` usage or runtime error.

**Score:** OK = 1, WARN = 0.5, CRIT = 0, averaged over evaluated checks.
`INFO` and `SKIP` are not counted. A high score does not mean a server is secure.

### Cron
```cron
0 * * * * root /usr/local/bin/healthcheck -w -q -d /var/lib/healthcheck >/dev/null 2>&1
```

### Prometheus (node_exporter textfile collector)
```bash
healthcheck -f prom -o /var/lib/node_exporter/textfile/healthcheck.prom
```

## Configuration
Copy `etc/healthcheck.conf.example` to `/etc/healthcheck.conf` (or use `-c FILE`)
to set thresholds, required services, backup folders and certificates.

## Platform support

| System | Status |
|---|---|
| Ubuntu 24.04 | tested during development |
| Debian, Rocky, Fedora, Alpine | covered by the CI matrix |
| Arch, openSUSE | supported in code, not yet tested |
| FreeBSD, macOS (with Bash ≥ 4) | experimental: partial checks, not yet tested |

## Project layout
```
bin/healthcheck   command line        lib/       model, terminal, exporters, dashboard
modules/          one file per area   etc/       configuration example
systemd/          service + timer     tests/     test suite
```

## Contributing
See [CONTRIBUTING.md](CONTRIBUTING.md) and [SECURITY.md](SECURITY.md).

## License
[MIT](LICENSE) © 2026 Sobhy NEGGAZI

## Author / Auteur

```console
$ whoami
Sobhy NEGGAZI

$ cat /etc/author.conf
NAME="Sobhy NEGGAZI"
PROJECT="linux-infra-healthcheck"
GITHUB="https://github.com/Sobhy-NEGGAZI"
LICENSE="MIT"
```
