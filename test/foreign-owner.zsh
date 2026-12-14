#!/usr/bin/env -S zsh -f
root=${0:A:h:h}
if [[ -z $CI ]] || ! sudo -n true 2>/dev/null; then
  print -r -- 'foreign-owner: skipped, needs CI with passwordless sudo'
  exit 0
fi
tmp=$(mktemp -d)
trap 'sudo rm -rf $tmp' EXIT

mkdir -p $tmp/stubs
for name in npm npx bun bunx pnpm pnpx yarn; do
  print -r -- '#!/bin/zsh -f
print -r -- ${0:t} ${(q-)@}' > $tmp/stubs/$name
  chmod +x $tmp/stubs/$name
done
ln -s $commands[jq] $tmp/stubs/jq
path=($tmp/stubs /usr/bin /bin)
export HOME=$tmp/home
unset NVM_DIR MISE_DATA_DIR
source $root/detour.plugin.zsh

scripts='"scripts": {"dev": "x"}'
typeset -A label

fixture() {
  local name=$1 tag=$2
  shift 2
  mkdir -p $tmp/$name
  print -r -- "{$scripts}" > $tmp/$name/package.json
  local file
  for file; do
    : > $tmp/$name/$file
  done
  label[$name]=$tag
}

: > $tmp/own-target

fixture foreign-link 'yarn (yarn.lock)' yarn.lock
ln -s $tmp/own-target $tmp/foreign-link/.yarnrc
sudo /usr/sbin/chown -h root $tmp/foreign-link/.yarnrc

fixture foreign-middle-link 'yarn (yarn.lock)' yarn.lock
ln -s $tmp/own-target $tmp/foreign-middle-link/hop
ln -s $tmp/foreign-middle-link/hop $tmp/foreign-middle-link/.yarnrc
sudo /usr/sbin/chown -h root $tmp/foreign-middle-link/hop

fixture foreign-lockfile '' bun.lock
sudo /usr/sbin/chown root $tmp/foreign-lockfile/bun.lock

typeset -A refused_by=(
  .yarnrc yarn
  .npmrc 'yarn pnpm'
  pnpm-workspace.yaml pnpm
  .pnpmfile.cjs pnpm
  package.json 'yarn pnpm'
)
for name in ${(k)refused_by}; do
  fixture above-$name/yarn 'yarn (yarn.lock)' yarn.lock
  fixture above-$name/pnpm 'pnpm (pnpm-lock.yaml)' pnpm-lock.yaml
  fixture above-$name/bun 'bun (bun.lock)' bun.lock
  : > $tmp/above-$name/$name
  sudo /usr/sbin/chown root $tmp/above-$name/$name
done

fixture foreign-dir/project 'yarn (yarn.lock)' yarn.lock
sudo /usr/sbin/chown root $tmp/foreign-dir

fixture foreign-dir-project '' bun.lock
mkdir $tmp/foreign-dir-project/sub
sudo /usr/sbin/chown root $tmp/foreign-dir-project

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

for at in foreign-link foreign-middle-link; do
  refuses 'npm run dev'
done

at=foreign-lockfile
passes 'npm install zod'

for name in ${(k)refused_by}; do
  for pm in yarn pnpm bun; do
    at=above-$name/$pm
    if (( ${${=refused_by[$name]}[(Ie)$pm]} )); then
      refuses 'npm run dev'
    else
      translates 'npm run dev' "$pm run dev"
    fi
  done
done

at=foreign-dir/project
translates 'npm run dev' 'yarn run dev'

at=foreign-dir-project/sub
passes 'npm install zod'

print -r -- "foreign-owner: $passed passed, $failed failed"
(( failed == 0 ))
