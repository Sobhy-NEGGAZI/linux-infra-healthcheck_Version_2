# Publier sur GitHub / Publishing

1. Sur GitHub : **New repository** → `linux-infra-healthcheck`, public, sans README ni licence.
2. Dans le dossier du projet :
```bash
git init -b main
git add .
git update-index --chmod=+x bin/healthcheck install.sh tests/run.sh
git commit -m "feat: linux-infra-healthcheck 2.0.0"
git remote add origin git@github.com:<votre-compte>/linux-infra-healthcheck.git
git push -u origin main
git tag -a v2.0.0 -m "v2.0.0" && git push origin v2.0.0
```
3. Vérifiez l'onglet **Actions** : la CI doit passer avant d'annoncer le projet.
4. **Settings → Security** : activez *Private vulnerability reporting*.
5. **About** → description : *Read-only Linux server health & security audit, with terminal and web dashboard.*
   Topics : `bash` `linux` `sysadmin` `monitoring` `healthcheck` `security-audit` `devops`.
6. Remplacez `<votre-compte>` / `<your-account>` dans les README.
