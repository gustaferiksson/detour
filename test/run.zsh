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
fixture builtin-scripts '"scripts": {"why": "x", "global": "x", "list": "x", "audit": "x", "uninstall": "x", "getcompletes": "x", "pkg": "x", "bugs": "x", "prefix": "x", "restart": "x", "ci": "x"}' 'npm (package-lock.json)' package-lock.json
fixture foreign-lock "$scripts" 'npm (package-lock.json)' package-lock.json
ln -s /etc/hosts $tmp/foreign-lock/bun.lock
fixture foreign-yarnrc "$scripts" 'yarn (yarn.lock)' yarn.lock
ln -s /etc/hosts $tmp/foreign-yarnrc/.yarnrc.yml
fixture foreign-dir "$scripts" '' bun.lock
ln -s /usr/bin $tmp/foreign-dir/root
fixture outside-home "$scripts" '' bun.lock home/project/index.ts
mkdir -p $tmp/none $tmp/lock-only $tmp/foreign-json
: > $tmp/lock-only/bun.lock
: > $tmp/foreign-json/bun.lock
ln -s /etc/hosts $tmp/foreign-json/package.json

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
translates 'npm update zod' 'bun update zod'
translates 'pnpm add -D zod' 'bun add --dev zod'
translates 'pnpm dev --port 3' 'bun run dev --port 3'
translates 'pnpm test' 'bun run test'
translates 'pnpm install --frozen-lockfile' 'bun install --frozen-lockfile'
translates 'yarn' 'bun install'
translates 'yarn --frozen-lockfile' 'bun install --frozen-lockfile'
translates 'yarn install --immutable' 'bun install --frozen-lockfile'
translates 'yarn add -E zod' 'bun add --exact zod'
translates 'yarn test' 'bun run test'
passes 'npx -y cowsay hi'
passes 'npm exec -- cowsay --hi'
passes 'npm exec cowsay --hi'
passes 'npm x tsc'
passes 'pnpx cowsay'
passes 'yarn dlx cowsay'
refuses 'npm outdated'
refuses 'npm install --save-peer zod'
refuses 'npm ci --foo'
refuses 'npm link'
refuses 'npm audit'
refuses 'npm run --silent dev'
refuses 'npm run whoami'
refuses 'npm run index.ts'
refuses 'pnpm run whoami'
refuses 'yarn run whoami'
refuses 'pnpm outdated'
refuses 'yarn outdated'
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
newline_arg=$'x\n' control_arg=$'\e[31m\tx'
notice="detour: npm → bun (bun.lock): bun run dev \$'x\\n'"
check 'npm run dev -- $newline_arg' "bun run dev ${(q-)newline_arg}" ${(b)notice} 0
check 'npx $newline_arg ""' "npx ${(q-)newline_arg} ''" '' 0
check 'detour npx a | tr "\0" .' 'npx.a' '' 0
check 'DETOUR_NUL_TERMINATED=1 detour npx a | tr "\0" .' 'npx.a.' '' 0
notice="detour: no faithful bun equivalent (bun.lock) for: npm link \$'\\C-[[31m\\tx'. Bypass with: command npm link \$'\\C-[[31m\\tx'"
check 'npm link $control_arg' '' ${(b)notice} 1

at=npm
translates 'bun run dev --port 3' 'npm run dev -- --port 3'
translates 'bun run dev -- --port 3' 'npm run dev -- --port 3'
translates 'bun dev' 'npm run dev'
translates 'yarn upgrade zod' 'npm update zod'
translates 'yarn add -D zod' 'npm install --save-dev zod'
translates 'yarn run dev -- --port 3' 'npm run dev -- --port 3'
translates 'pnpm t' 'npm run test'
refuses 'bun add -d zod'
refuses 'bun install'
refuses 'bun install zod'
refuses 'bun install --frozen-lockfile'
refuses 'bun ci'
refuses 'bun remove zod'
refuses 'bun uninstall zod'
refuses 'bun update'
refuses 'pnpm install'
refuses 'pnpm add zod'
refuses 'pnpm rm zod'
refuses 'pnpm update'
refuses 'yarn outdated'
passes 'bunx cowsay hi'
passes 'bun x cowsay'
passes 'bunx --bun cowsay'
passes 'pnpm dlx --package x cowsay'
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

at=shrinkwrap
translates 'bun run dev' 'npm run dev'

at=bunb
translates 'npm install zod' 'bun add zod'

at=pnpm
translates 'npm install -D zod' 'pnpm add --save-dev zod'
translates 'npm ci' 'pnpm install --frozen-lockfile'
translates 'bun run dev' 'pnpm run dev'
translates 'yarn remove zod' 'pnpm remove zod'
translates 'npm run dev -- --port 3' 'pnpm run dev --port 3'
passes 'pnpm add zod'
passes 'npx cowsay'
passes 'bunx cowsay'

at=yarn
translates 'npm install zod' 'yarn add zod'
translates 'npm install' 'yarn install'
translates 'npm ci' 'yarn install --frozen-lockfile'
translates 'npm update' 'yarn upgrade'
translates 'npm run dev -- --port 3' 'yarn run dev --port 3'
translates 'npm i -E -O zod' 'yarn add --exact --optional zod'
translates 'bun dev' 'yarn run dev'
refuses 'npm outdated'
refuses 'pnpm add -O zod'
refuses 'bun add -d -E zod'
passes 'npx cowsay'
passes 'npm exec cowsay'

at=berry
translates 'npm ci' 'yarn install --immutable'
translates 'npm run dev' 'yarn run dev'
passes 'npx cowsay'
refuses 'bun i'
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
refuses 'npm test'
refuses 'npm start'
refuses 'pnpm dev'

at=none
passes 'npm install zod'
passes 'bun add zod'
passes 'yarn'

at=mixed
passes 'npm install zod'

at=lock-only
passes 'npm install zod'

at=foreign-json
passes 'npm install zod'

at=foreign-lock
translates 'bun run dev' 'npm run dev'

at=foreign-yarnrc
translates 'npm ci' 'yarn install --frozen-lockfile'

at=foreign-dir/root
passes 'npm install zod'

at=outside-home/home/project
check 'HOME=$tmp/outside-home/home npm install zod' 'npm install zod' '' 0
check 'HOME=$tmp/outside-home npm install zod' 'bun add zod' '*' 0

at=builtin-scripts
refuses 'yarn why zod'
refuses 'yarn global add zx'
refuses 'yarn audit'
refuses 'yarn list'
refuses 'pnpm why zod'
refuses 'pnpm list'
refuses 'pnpm audit'
refuses 'pnpm pkg'
refuses 'pnpm bugs'
refuses 'pnpm prefix'
refuses 'pnpm restart'
refuses 'bun audit'
refuses 'bun list'
passes 'bun getcompletes'
translates 'pnpm run pkg' 'npm run pkg'
translates 'bun run audit' 'npm run audit'
translates 'yarn run list' 'npm run list'

at=npm
nvm() {
  unset -f nvm node npm npx corepack yarn
  nvm_version() { }
}
check 'yarn add zod; (( $+functions[npm] )) && print restored' $'npm install zod\nrestored' '*' 0

print -r -- "$passed passed, $failed failed"
(( failed == 0 ))
