# 🩺 linux-infra-healthcheck

```bash
# ==============================================
#  Project : linux-infra-healthcheck  v2.0.0
#  Author  : Sobhy NEGGAZI
#  GitHub  : https://github.com/Sobhy-NEGGAZI
#  License : MIT
# ==============================================
```

**Français** · [English](README.md)

**Une seule commande, en lecture seule, pour connaître la santé et l'exposition d'un serveur Linux.**
Bash pur (≥ 4), sans agent ni dépendance à installer pour l'audit.

![Vue terminal](docs/terminal.png)
![Tableau de bord web](docs/dashboard.png)

## Démarrage rapide
```bash
git clone https://github.com/Sobhy-NEGGAZI/linux-infra-healthcheck_Version_2.git
cd linux-infra-healthcheck_Version_2
sudo ./bin/healthcheck --lang fr          # audit dans le terminal
sudo ./bin/healthcheck --lang fr --web    # + tableau de bord ./reports/index.html
sudo ./install.sh --timer                 # installation + exécution chaque heure
```
Sans root, les contrôles qui exigent des privilèges affichent `SKIP`.

## Modules
`system`, `cpu`, `memory`, `disk`, `processes`, `services`, `network`, `security`,
`updates`, `logs`, `time`, `certs`, `containers`, `backup`

## Usages courants
| Besoin | Commande |
|---|---|
| Anomalies seulement | `healthcheck -q` |
| Certains modules | `healthcheck -m disk,services,security` |
| Vue en direct | `healthcheck --watch 10` |
| Export | `healthcheck -f json\|csv\|md\|prom -o fichier` |
| Web local | `sudo healthcheck -w --serve 8080` |
| Web distant | `ssh -L 8080:127.0.0.1:8080 admin@serveur` |
| Alerte | `healthcheck --webhook "$URL"` |

**Codes de sortie :** `0` OK · `1` avertissement · `2` critique · `3` erreur.

**Score :** OK = 1, WARN = 0,5, CRIT = 0, sur les contrôles évalués.
Un score élevé ne garantit pas qu'un serveur est sécurisé.

## Configuration
Copiez `etc/healthcheck.conf.example` vers `/etc/healthcheck.conf` :
seuils, services obligatoires, sauvegardes, certificats.

## Compatibilité
Testé pendant le développement sur Ubuntu 24.04. Debian, Rocky, Fedora et Alpine
sont prévus dans la CI. Arch et openSUSE sont pris en charge dans le code mais non testés.
FreeBSD et macOS sont expérimentaux.

Voir [CONTRIBUTING.md](CONTRIBUTING.md), [SECURITY.md](SECURITY.md). Licence [MIT](LICENSE).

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
