#!/usr/bin/env -S zsh -f
root=${0:A:h:h}
tmp=$(mktemp -d)
trap 'rm -rf $tmp' EXIT

mkdir -p $tmp/stubs
for name in npm npx bun bunx pnpm pnpx yarn; do
  print -r -- '#!/bin/zsh -f
print -r -- ${0:t} ${(q-)@}
exit ${STUB_EXIT:-0}' > $tmp/stubs/$name
  chmod +x $tmp/stubs/$name
done
ln -s $commands[jq] $tmp/stubs/jq
path=($tmp/stubs /usr/bin /bin)
source $root/detour.plugin.zsh

scripts='"scripts": {"dev": "x", "test": "x", "start": "x"}'
typeset -A label

fixture() {
  local name=$1 json=$2 tag=$3
  shift 3
  mkdir -p $tmp/$name
  print -r -- "{$json}" > $tmp/$name/package.json
  local file
  for file; do
    mkdir -p $tmp/$name/${file:h}
    : > $tmp/$name/$file
  done
  label[$name]=$tag
}

fixture npm "$scripts" 'npm (package-lock.json)' package-lock.json index.ts
fixture shrinkwrap "$scripts" 'npm (npm-shrinkwrap.json)' npm-shrinkwrap.json
fixture bun "$scripts" 'bun (bun.lock)' bun.lock
fixture bunb "$scripts" 'bun (bun.lockb)' bun.lockb
fixture pnpm "$scripts" 'pnpm (pnpm-lock.yaml)' pnpm-lock.yaml
fixture yarn "$scripts" 'yarn (yarn.lock)' yarn.lock
fixture berry "$scripts" 'yarn (yarn.lock)' yarn.lock .yarnrc.yml
fixture pm-pnpm '"packageManager": "pnpm@9.1.0+sha512.abc"' 'pnpm (packageManager)' package-lock.json
fixture pm-berry '"packageManager": "yarn@4.5.0"' 'yarn (packageManager)'
fixture mono '"workspaces": ["packages/*"]' 'bun (bun.lock)' bun.lock
fixture mono/packages/app '"scripts": {"app-dev": "x"}' 'bun (bun.lock)'
fixture mixed '' '' bun.lock package-lock.json
fixture builtin-scripts '"scripts": {"why": "x", "global": "x", "list": "x"}' 'bun (bun.lock)' bun.lock
fixture bun-local-tsc "$scripts" 'bun (bun.lock)' bun.lock node_modules/.bin/tsc
fixture pnpm-local-typescript "$scripts" 'pnpm (pnpm-lock.yaml)' pnpm-lock.yaml node_modules/typescript/package.json
mkdir -p $tmp/none

passed=0 failed=0
at=

check() {
  local line=$1 want_out=$2 want_err=$3 want_rc=$4 out err rc
  out=$(cd $tmp/$at && eval $line 2>$tmp/stderr)
  rc=$?
  err=$(<$tmp/stderr)
  if [[ $out == $want_out && $err == ${~want_err} && $rc == $want_rc ]]; then
    (( passed++ ))
    return
  fi
  (( failed++ ))
  print -r -- "FAIL [$at] $line"
  print -r -- "  stdout: $out"$'\n'"  stderr: $err"$'\n'"  exit:   $rc"
}

translates() {
  local notice="detour: ${1%% *} → $label[$at]: $2"
  check $1 $2 ${(b)notice} 0
}
passes() { check $1 $1 '' 0 }
refuses() { check $1 '' 'detour: no faithful *' 1 }

at=bun
translates 'npm install' 'bun install'
translates 'npm i' 'bun install'
translates 'npm install zod' 'bun add zod'
translates 'npm i -D typescript' 'bun add --dev typescript'
translates 'npm add --save-exact -O zod' 'bun add --exact --optional zod'
translates 'npm ci' 'bun install --frozen-lockfile'
translates 'npm uninstall zod' 'bun remove zod'
translates 'npm run dev -- --port 3' 'bun run dev --port 3'
translates "npm run dev -- ''" "bun run dev ''"
translates 'npm test' 'bun run test'
translates 'npm t -- --watch' 'bun run test --watch'
translates 'npm start' 'bun run start'
translates 'npx -y cowsay hi' 'bunx cowsay hi'
translates 'npm exec -- cowsay --hi' 'bunx cowsay --hi'
translates 'npm update zod' 'bun update zod'
translates 'npm outdated' 'bun outdated'
translates 'pnpm add -D zod' 'bun add --dev zod'
translates 'pnpm dev --port 3' 'bun run dev --port 3'
translates 'pnpm test' 'bun run test'
translates 'pnpx cowsay' 'bunx cowsay'
translates 'pnpm install --frozen-lockfile' 'bun install --frozen-lockfile'
translates 'yarn' 'bun install'
translates 'yarn --frozen-lockfile' 'bun install --frozen-lockfile'
translates 'yarn install --immutable' 'bun install --frozen-lockfile'
translates 'yarn add -E zod' 'bun add --exact zod'
translates 'yarn dlx cowsay' 'bunx cowsay'
translates 'yarn test' 'bun run test'
refuses 'npm install --save-peer zod'
refuses 'npm ci --foo'
refuses 'npm link'
refuses 'npm audit'
refuses 'npm run --silent dev'
refuses 'npm exec cowsay --hi'
refuses 'npm uninstall'
refuses 'npm install -D'
refuses 'pnpm frobnicate'
refuses 'pnpm exec tsc'
refuses 'yarn install zod'
refuses 'yarn up zod'
refuses 'yarn --cwd x add zod'
passes 'bun add zod'
passes 'bun test'
passes 'npm install -g zx'
passes 'pnpm add --global zx'
passes 'npm view zod'
passes 'npm whoami'
passes 'npm init vite'
passes 'npm --version'
passes 'npm'
passes 'npx --version'
check 'STUB_EXIT=3 npm install' 'bun install' '*' 3
check 'p=$PATH; unset -f npm; eval "$(detour init zsh)"; [[ $PATH == $p ]] && npm install zod' 'bun add zod' '*' 0
check 'detour init bash' '' 'usage: detour init zsh' 2
check 'detour node index.js' '' 'usage: detour init zsh' 2

at=npm
translates 'bun run dev --port 3' 'npm run dev -- --port 3'
translates 'bun run dev -- --port 3' 'npm run dev -- --port 3'
translates 'bun dev' 'npm run dev'
translates 'bun add -d zod' 'npm install --save-dev zod'
translates 'bun a -D -E zod' 'npm install --save-dev --save-exact zod'
translates 'bun add --optional zod' 'npm install --save-optional zod'
translates 'bun install zod' 'npm install zod'
translates 'bun install --frozen-lockfile' 'npm ci'
translates 'bun ci' 'npm ci'
translates 'bun remove zod' 'npm uninstall zod'
translates 'bunx cowsay hi' 'npx cowsay hi'
translates 'bun x cowsay' 'npx cowsay'
translates 'bun update' 'npm update'
translates 'yarn upgrade zod' 'npm update zod'
translates 'yarn outdated' 'npm outdated'
translates 'yarn run dev -- --port 3' 'npm run dev -- --port 3'
translates 'pnpm t' 'npm run test'
translates 'pnpm rm zod' 'npm uninstall zod'
passes 'bun index.ts'
passes 'bun run index.ts'
passes 'bun ./scripts/x.ts'
passes 'bun test'
passes 'bun build ./index.ts'
passes 'bun --watch index.ts'
passes 'bun upgrade'
passes 'bun create vite'
passes 'bun nonscript'
passes 'bun run nonscript'
passes 'npm install zod'
refuses 'bun pm ls'
refuses 'bun add --peer zod'
refuses 'bunx --bun cowsay'
refuses 'pnpm dlx --package x cowsay'

at=shrinkwrap
translates 'bun add zod' 'npm install zod'

at=bunb
translates 'npm install zod' 'bun add zod'

at=pnpm
translates 'npm install -D zod' 'pnpm add --save-dev zod'
translates 'npm ci' 'pnpm install --frozen-lockfile'
translates 'npx cowsay' 'pnpm dlx cowsay'
translates 'bunx cowsay' 'pnpm dlx cowsay'
translates 'bun run dev' 'pnpm run dev'
translates 'yarn remove zod' 'pnpm remove zod'
translates 'npm run dev -- --port 3' 'pnpm run dev --port 3'
passes 'pnpm add zod'

at=yarn
translates 'npm install zod' 'yarn add zod'
translates 'npm install' 'yarn install'
translates 'npm ci' 'yarn install --frozen-lockfile'
translates 'npm update' 'yarn upgrade'
translates 'npm outdated' 'yarn outdated'
translates 'npm run dev -- --port 3' 'yarn run dev --port 3'
translates 'pnpm add -O zod' 'yarn add --optional zod'
translates 'bun add -d -E zod' 'yarn add --dev --exact zod'
refuses 'npx cowsay'

at=berry
translates 'npm ci' 'yarn install --immutable'
translates 'npx cowsay' 'yarn dlx cowsay'
translates 'bun i' 'yarn install'
refuses 'npm update'
refuses 'npm outdated'

at=pm-pnpm
translates 'npm install zod' 'pnpm add zod'
passes 'pnpm add zod'

at=pm-berry
translates 'npm ci' 'yarn install --immutable'

at=mono/packages/app
translates 'npm run app-dev' 'bun run app-dev'
translates 'pnpm app-dev' 'bun run app-dev'
translates 'npm install zod' 'bun add zod'

at=none
passes 'npm install zod'
passes 'bun add zod'
passes 'yarn'

at=mixed
passes 'npm install zod'

at=builtin-scripts
refuses 'yarn why zod'
refuses 'yarn global add zx'
refuses 'pnpm why zod'
refuses 'pnpm list'

at=bun-local-tsc
refuses 'pnpm dlx tsc'
refuses 'pnpx tsc'
refuses 'yarn dlx tsc'
translates 'npx tsc' 'bunx tsc'
translates 'pnpm dlx cowsay' 'bunx cowsay'

at=pnpm-local-typescript
refuses 'npx typescript'
refuses 'bunx typescript@5'
translates 'npx cowsay' 'pnpm dlx cowsay'

at=npm
nvm() {
  unset -f nvm node npm npx corepack yarn
  nvm_version() { }
}
check 'pnpm add zod; (( $+functions[npm] )) && print restored' $'npm install zod\nrestored' '*' 0

print -r -- "$passed passed, $failed failed"
(( failed == 0 ))
