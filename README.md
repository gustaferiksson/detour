# detour

Type the package manager you're used to; detour runs the one the project actually uses.

```console
$ npm install zod            # in a bun project
detour: npm → bun (bun.lock): bun add zod
```

## Install

```sh
git clone https://github.com/gustaferiksson/detour ~/.detour
echo 'source ~/.detour/detour.plugin.zsh' >> ~/.zshrc
```

Works with zsh plugin managers too (`detour.plugin.zsh`). Source it after any lazy nvm setup so its wrappers win.

## What translates

The project's package manager comes from `packageManager` in package.json, else the nearest lockfile.

| Intent | npm | bun | pnpm | yarn |
| --- | --- | --- | --- | --- |
| install | `npm install` | `bun install` | `pnpm install` | `yarn install` |
| frozen install | `npm ci` | `bun install --frozen-lockfile` | `pnpm install --frozen-lockfile` | `--frozen-lockfile` / `--immutable` |
| add (`-D`, `-E`, `-O`) | `npm install <pkg>` | `bun add <pkg>` | `pnpm add <pkg>` | `yarn add <pkg>` |
| remove | `npm uninstall` | `bun remove` | `pnpm remove` | `yarn remove` |
| run script | `npm run <s> -- <args>` | `bun run <s> <args>` | `pnpm run <s> <args>` | `yarn run <s> <args>` |
| exec | `npx` | `bunx` | `pnpm dlx` | `yarn dlx` (berry) |
| update | `npm update` | `bun update` | `pnpm update` | `yarn upgrade` (classic) |
| outdated | `npm outdated` | `bun outdated` | `pnpm outdated` | `yarn outdated` (classic) |

Shorthands like `bun dev` or `pnpm dev` count as a script run when `dev` is a script; `npm test` becomes `bun run test`, never bun's test runner.

Everything else passes through untouched: matching package managers, no project, global installs, registry and account commands, and bun as a runtime (`bun file.ts`, `bun test`, `bun build`).

A project command with no faithful equivalent (an unknown flag, `npm link`, `npx` in a yarn classic repo) prints an error and runs nothing.

To skip detour once, use `command npm ...`.
