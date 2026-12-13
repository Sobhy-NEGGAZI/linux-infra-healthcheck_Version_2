# Contributing

Contributions are welcome — code, translations, tests on other systems.

## Rules for checks
1. **Read-only.** No configuration change, no package installation, no download.
2. **Honest.** If a tool or permission is missing, report `SKIP`, never `OK`.
3. **No secrets.** Never collect process arguments, environment or file contents.
4. **Time-bounded.** Wrap slow commands with `run_t`.

## Add a module
Create `modules/NN_name.sh` (NN sets the order) containing one function:

```bash
mod_name() {
    add OK name.example "$(t "English title" "Titre français")" "value" "detail" "suggested command"
}
```
Statuses: `OK INFO WARN CRIT SKIP`. Add the module title in `lib/ui.sh`
(`module_title`). The terminal, JSON, CSV, Markdown and web outputs follow
automatically.

## Before a pull request
`make check` (needs ShellCheck). One topic per pull request.
