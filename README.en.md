# Tarefas

To-do list in the [Omarchy](https://omarchy.org) bar, made for [Obsidian](https://obsidian.md) vaults. Tasks live in plain Markdown files (`- [ ]` and `- [x]`), so you can edit them in the bar, in Obsidian or anywhere else. [Português](README.md)

![Panel with tasks and completed tasks](preview.png)

One tab per vault plus a second row for the domains (folders) inside it, clickable `[[links]]`, note suggestions after typing `[[`, drag to reorder, and an archive of completed tasks in `.done/dd-mm-yyyy.md` next to the source file.

## Install

```bash
omarchy plugin add https://github.com/pedrogomesleite/omarchy-tarefas.git --enable
```

## Pending setup

These depend on your computer, so they ship empty. Until they are set, the icon uses the alert color and the panel says what is missing. See [`configuracao.exemplo.json`](configuracao.exemplo.json).

```bash
omarchy bar set io.github.pedrogomesleite.tarefas pasta "FOLDER"
omarchy bar set io.github.pedrogomesleite.tarefas arquivo "FILE.md"
```

`pasta` is a vault or a folder with several vaults. `arquivo` is the name of the task files, searched recursively. The optional `idioma` is `pt` or `en`; empty follows Omarchy.

## Usage

Each top-level folder of a vault that has a task file, even an empty one, is a domain. With only the vault selected you see every task grouped by domain, and tasks at the vault root go under "General". With a domain selected, the list, the counter, the broom and new tasks apply to it alone. Completed tasks are grouped by day, then by domain.

Click the icon to open the panel, a circle to complete a task, the counter to see completed tasks and one of those to bring it back. The broom moves completed tasks to `.done`. Keyboard: arrows, `Enter`, `Tab` (vault), `←` `→` (domain), `n` (new), `c` (completed), `Ctrl` + arrows (reorder), `Esc`.

Other programs can add tasks:

```bash
omarchy-shell io.github.pedrogomesleite.tarefas adicionar "Vault" "Review [[Note]]"
omarchy-shell io.github.pedrogomesleite.tarefas adicionar "Vault/Domain" "Review [[Note]]"
```

A script or AI agent can report a task as solved. The notification has a button to mark it as completed, stays until clicked or closed, and never blocks the caller:

```bash
~/.config/omarchy/plugins/io.github.pedrogomesleite.tarefas/bin/tarefas avisar "Vault" "Exact task text"
```

The shell does not tell plugins about shutdown. To archive then, call `bin/tarefas limpar --resumo` from your own shutdown script.

## Dependencies

All included in Omarchy: `python3`, `inotifywait`, `omarchy-notification-send`, `notify-send`, `xdg-open`. Obsidian is only needed to open notes. The plugin does not use the network.

## Remove

```bash
omarchy plugin remove io.github.pedrogomesleite.tarefas
```

Your task files and `.done` folders stay.

MIT license.
