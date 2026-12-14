# detour

Type the package manager you're used to; detour runs the one the project actually uses.

```console
$ npm install zod            # in a bun project
detour: npm → bun (bun.lock): bun add zod
```

## Install

```sh
brew install gustaferiksson/tap/detour
echo 'eval "$(detour init zsh)"' >> ~/.zshrc
```

Works with zsh plugin managers via `detour.plugin.zsh`. Put the line after any lazy nvm setup so its wrappers win.

## What translates

The project's package manager comes from `packageManager` in package.json, else the nearest lockfile.

| Intent | npm | bun | pnpm | yarn |
| --- | --- | --- | --- | --- |
| install | `npm install` | `bun install` | `pnpm install` | `yarn install` |
| frozen install | `npm ci` | `bun install --frozen-lockfile` | `pnpm install --frozen-lockfile` | `--frozen-lockfile` / `--immutable` |
| add (`-D`, `-E`, `-O`) | `npm install <pkg>` | `bun add <pkg>` | `pnpm add <pkg>` | `yarn add <pkg>` |
| remove | `npm uninstall` | `bun remove` | `pnpm remove` | `yarn remove` |
| run script | `npm run <s> -- <args>` | `bun run <s> <args>` | `pnpm run <s> <args>` | `yarn run <s> <args>` |
| update | `npm update` | `bun update` | `pnpm update` | `yarn upgrade` (classic) |

Shorthands like `bun dev` or `pnpm dev` count as a script run when `dev` is a script and not a built-in command; `npm test` becomes `bun run test`, never bun's test runner.

Everything else passes through untouched: matching package managers, no project, global installs, registry and account commands, exec commands (`npx`, `bunx`, `pnpx`, `npm exec`, `bun x`, `pnpm dlx`, `yarn dlx`), and bun as a runtime (`bun file.ts`, `bun test`, `bun build`).

A project command with no faithful equivalent (an unknown flag, `npm link`, `outdated`, a script that doesn't exist) prints an error and runs nothing. So do bun and pnpm install, add, remove and update in npm or yarn repos: those would run dependency install scripts that bun and pnpm block by default.

To skip detour once, use `command npm ...`.
