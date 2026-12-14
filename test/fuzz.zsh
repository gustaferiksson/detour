#!/usr/bin/env -S zsh -f
setopt extendedglob
zmodload zsh/files zsh/mapfile zsh/datetime
root=${0:A:h:h}
tmp=$(mktemp -d)
trap 'cd /; rm -rf $tmp' EXIT

iterations=${FUZZ_ITERATIONS:-2000}
rng=${FUZZ_SEED:-$(( (RANDOM << 15 | RANDOM) % 2147483646 + 1 ))}
first_seed=$rng

mkdir -p $tmp/stubs
for name in npm npx bun bunx pnpm pnpx yarn; do
  print -r -- '#!/bin/zsh -f
executed=(${0:t} "$@")
print -rn -- "${(j: :)${(@qq)executed}}" > $STUB_LOG' > $tmp/stubs/$name
  chmod 755 $tmp/stubs/$name
done
ln -s $commands[jq] $tmp/stubs/jq
path=($tmp/stubs /usr/bin /bin)
export HOME=$tmp/home
unset NVM_DIR MISE_DATA_DIR
source $root/detour.plugin.zsh
export STUB_LOG=$tmp/executed

typed_pms=(npm npx bun bunx pnpm pnpx yarn)
usage_words=(node deno NPM corepack '')
typeset -A first_words=(
  npm 'install i in add ci clean-install ic install-clean uninstall un remove rm r run run-script test t tst start stop restart exec x update up upgrade outdated link audit view whoami init'
  npx '-y --yes -- --bun --package cowsay tsc zod'
  bun 'install i ci add a remove rm r run x update up outdated link pm why test build create upgrade'
  bunx '-- --bun -y cowsay tsc vite'
  pnpm 'install i add remove rm uninstall un run run-script test t tst dlx update up upgrade outdated exec why list audit'
  pnpx '-- --yes cowsay tsc typescript'
  yarn 'install add remove run dlx upgrade outdated up why global list --frozen-lockfile --immutable'
)
package_names=(zod typescript @types/node zod@3 '@scope/pkg@^1.2.0' cowsay tsc vite ./local file:../x git+https://x.test/y.git)
flag_tokens=(-D --save-dev -E --save-exact -O --save-optional -d --dev --exact --optional --frozen-lockfile --immutable -y --yes -g --global --location=global -h --help -v --version --silent -w --filter --cwd --bun --package -P --prod --port=3 - -zod --evil --use-yarnrc --use-yarnrc=x)
dashdash=(--)
odd_tokens=('' 'two words' ' lead' "it's" 'say "hi"' $'\x60x\x60' '*' 'pkg*' '[ab]' '?' zöd 日本 🎉 $'a\tb' $'a\nb' $'x\n' $'\e[31mred')
script_names=(dev test start build why list global link x lint 'my script' zöd -x)
bin_names=(tsc cowsay vite typescript)
lockfiles=(bun.lock bun.lockb npm-shrinkwrap.json package-lock.json pnpm-lock.yaml yarn.lock)
typeset -A lockfile_pm=(bun.lock bun bun.lockb bun npm-shrinkwrap.json npm package-lock.json npm pnpm-lock.yaml pnpm yarn.lock yarn)
package_managers=(
  '' ''
  '' ''
  '"packageManager": "npm@10.2.0"' npm
  '"packageManager": "bun@1.1.0"' bun
  '"packageManager": "pnpm@9.1.0+sha512.abc"' pnpm
  '"packageManager": "pnpm"' !
  '"packageManager": "yarn@1.22.19"' yarn
  '"packageManager": "yarn@4.5.0"' yarn
  '"packageManager": "yarn@https://x.test/y.tgz"' !
  '"packageManag\u0065r": "pnpm@9.1.0"' pnpm
  '"packageManag\u0065r": "yarn@file:y.tgz"' !
  '"packageManager": "deno@1.0.0"' !
  '"packageManager": ""' !
  '"packageManager": 42' !
  '"engines": {"packageManager": "pnpm@9"}' ''
)
consumed_flags=(-- -D --save-dev -E --save-exact -O --save-optional -d --dev --exact --optional --frozen-lockfile --immutable -y --yes)
generated_flags=(--save-dev --save-exact --save-optional --dev --exact --optional --frozen-lockfile --immutable)

typeset -A violations shortest shortest_length

pick() {
  rng=$(( rng * 48271 % 2147483647 ))
  REPLY=${@[rng % $# + 1]}
}

draw_token() {
  pick package_names package_names package_names flag_tokens flag_tokens dashdash odd_tokens odd_tokens script_names
  pick "${(@P)REPLY[@]}"
}

build_fixture() {
  cd $tmp
  rm -rf $tmp/w
  mkdir -p $tmp/w/a/b
  fixture=() level_pm=() level_locks=() level_json=() level_scripts=() level_ignore=() level_foreign_yarnrc=() level_foreign_json=()
  unset npm_config_ignore_scripts YARN_ENABLE_SCRIPTS
  pick '' '' '' '' '' '' '' '' npm_config_ignore_scripts=true YARN_ENABLE_SCRIPTS=0
  [[ -n $REPLY ]] && export $REPLY && fixture+=($REPLY)
  pick 1 2 3 4 5 6 7 8 9 10
  local none=$(( REPLY == 1 ))
  local level dir pair lockfile json name
  local -a parts scripts names locks

  for level in 1 2 3; do
    dir=$tmp/w${${:-/a/b}[1,(level - 1) * 2]}
    level_pm[level]= level_locks[level]= level_json[level]= level_scripts[level]= level_ignore[level]= level_foreign_yarnrc[level]= level_foreign_json[level]=
    (( none )) && continue

    pick 0 1
    if (( REPLY )); then
      pick {0..$(( $#package_managers / 2 - 1 ))}
      pair=$REPLY
      scripts=() names=()
      for name in $script_names; do
        pick 0 0 1
        (( REPLY )) || continue
        scripts+=("\"$name\": \"x\"")
        names+=($name)
      done
      parts=(${package_managers[pair * 2 + 1]} "\"scripts\": {${(j:, :)scripts}}")
      json="{${(j:, :)${(@)parts:#}}}"
      print -r -- $json > $dir/package.json
      level_pm[level]=${package_managers[pair * 2 + 2]}
      level_json[level]=1
      level_scripts[level]=${(pj:\0:)names}
      fixture+=("${dir#$tmp/}/package.json $json")
    fi

    pick 0 0 1 1 2
    locks=()
    repeat $REPLY; do
      pick $lockfiles
      : > $dir/$REPLY
      locks+=($REPLY)
      fixture+=(${dir#$tmp/}/$REPLY)
    done
    level_locks[level]=${(j: :)${(u)locks/(#m)*/$lockfile_pm[$MATCH]}}

    pick 0 0 0 0 0 0 1 2
    (( REPLY )) && : > $dir/.yarnrc.yml && fixture+=(${dir#$tmp/}/.yarnrc.yml)
    (( REPLY == 2 )) && print -r -- 'enableScripts: false' > $dir/.yarnrc.yml && level_ignore[level]=1 && fixture+=('  enableScripts: false')

    pick 0 0 0 0 0 1
    (( REPLY && ! level_json[level] )) && ln -s /etc/hosts $dir/package.json && level_foreign_json[level]=1 && fixture+=("${dir#$tmp/}/package.json -> /etc/hosts")

    pick 0 0 0 0 0 1
    (( REPLY )) && print -r -- 'ignore-scripts=true' > $dir/.npmrc && level_ignore[level]=1 && fixture+=(${dir#$tmp/}/.npmrc)

    pick 0 0 0 0 0 1
    (( REPLY )) && ln -s /etc/hosts $dir/.yarnrc && level_foreign_yarnrc[level]=1 && fixture+=("${dir#$tmp/}/.yarnrc -> /etc/hosts")

    pick 0 0 1
    (( REPLY )) || continue
    pick $bin_names
    name=$REPLY
    pick node_modules/.bin/$name node_modules/$name/package.json
    mkdir -p $dir/$REPLY:h
    : > $dir/$REPLY
    fixture+=(${dir#$tmp/}/$REPLY)
  done

  pick 1 2 3
  cwd_level=$REPLY
  cwd=$tmp/w${${:-/a/b}[1,(cwd_level - 1) * 2]}
  ignores_scripts=${npm_config_ignore_scripts:+1}${YARN_ENABLE_SCRIPTS:+1}${(j::)level_ignore[1,cwd_level]}
  foreign_yarnrc=${(j::)level_foreign_yarnrc[1,cwd_level]}
  foreign_json=${(j::)level_foreign_json[1,cwd_level]}

  project_pm= project_scripts=()
  for (( level = cwd_level; level >= 1; level-- )); do
    (( level_json[level] )) || continue
    project_scripts=("${(@0)level_scripts[level]}")
    break
  done
  (( level )) || return

  (( ${${level_pm[1,cwd_level]}[(Ie)!]} )) && return
  local -a pms
  for (( level = cwd_level; level >= 1; level-- )); do
    [[ -n $level_pm[level] ]] && { project_pm=$level_pm[level]; break }
    pms=(${=${(u)=level_locks[level]}})
    (( $#pms == 1 )) && { project_pm=$pms; break }
    (( $#pms > 1 )) && break
  done
}

generate_argv() {
  pick {1..40}
  if (( REPLY == 1 )); then
    pick "$usage_words[@]"
    typed=$REPLY
  else
    pick $typed_pms
    typed=$REPLY
  fi
  args=()

  pick {1..10}
  (( REPLY == 1 )) && return
  pick 0 1 1 1
  if (( REPLY && $+first_words[$typed] )); then
    pick ${=first_words[$typed]} $script_names
    args+=($REPLY)
  else
    draw_token
    args+=("$REPLY")
  fi

  pick 0 1 1 2 2 3 4
  repeat $REPLY; do
    draw_token
    args+=("$REPLY")
  done
}

violate() {
  local name=$1
  (( violations[$name]++ ))
  (( $+shortest[$name] && $#args >= shortest_length[$name] )) && return
  shortest_length[$name]=$#args
  shortest[$name]="FUZZ_SEED=$case_seed: in ${cwd#$tmp/} [${(j:; :)fixture}] ran $typed ${(j: :)${(@q+)args}} -> exit $rc, stdout (${(j: :)${(@q+)executed}}), stderr ${(q+)err}"
}

run_case() {
  cd $cwd
  $root/bin/detour $typed "$args[@]" > $tmp/out 2> $tmp/err
  rc=$?
  out=$mapfile[$tmp/out] err=$mapfile[$tmp/err]
  executed=("${(@ps:\0:)out}")
  (( $typed_pms[(Ie)$typed] )) || return

  rm -f $STUB_LOG
  $typed "$args[@]" > /dev/null 2> $tmp/werr
  wrc=$?
  werr=$mapfile[$tmp/werr]
}

check_usage() {
  (( rc == 2 && ! $#out )) || violate usage_exit
}

check_refusal() {
  [[ -z $out ]] || violate refusal_executes
  [[ ! -e $STUB_LOG ]] || violate wrapper_refusal_executes
  [[ $err == 'detour: no faithful '* ]] || violate refusal_message
  [[ $err != *"detour: $typed → "* ]] || violate notice_and_refusal
}

check_passthrough() {
  local -a typed_argv=($typed "$args[@]")
  [[ $#executed == $#typed_argv && ${(pj:\0:)executed} == ${(pj:\0:)typed_argv} ]] || violate passthrough_byte_exact
}

check_translation() {
  local -a rest=("${(@)executed[2,-1]}")
  [[ -n $project_pm ]] || violate translated_without_project
  [[ $executed[1] == $project_pm && $executed[1] != $typed ]] || violate wrong_package_manager
  [[ $err != *'detour: no faithful'* ]] || violate notice_and_refusal
  [[ $rest[1] != run ]] || (( $project_scripts[(Ie)$rest[2]] )) || violate run_without_script
  [[ $typed == (bun|pnpm) && $rest[1] != run ]] && violate install_family_from_bun_pnpm
  [[ -n $ignores_scripts && $rest[1] != run ]] && violate install_family_ignoring_ignore_scripts
  [[ $executed[1] == yarn && -n $foreign_yarnrc ]] && violate yarn_with_foreign_yarnrc
  [[ $executed[1] == (yarn|pnpm) && -n $foreign_json ]] && violate corepack_with_foreign_package_json
  [[ $executed[1] == yarn ]] && (( ${rest[(I)--use-yarnrc*]} )) && violate yarn_with_use_yarnrc
  [[ $rest[1] != outdated ]] || violate outdated_translated

  local line=${err%$'\n'}
  [[ $err == *$'\n' && $line != *$'\n'* ]] || violate notice_not_one_line
  [[ ${line//$'\e['[0-9;]#m/} != *[$'\1'-$'\37'$'\177']* ]] || violate notice_control_characters

  local -a user_tokens=("$args[@]")
  [[ $typed == (npm|bun|pnpm|yarn) ]] && shift user_tokens 2> /dev/null
  local token index=1
  for token in "$user_tokens[@]"; do
    (( $consumed_flags[(Ie)$token] )) && continue
    while (( index <= $#rest )) && [[ $rest[index] != "$token" ]]; do
      (( index++ ))
    done
    (( index > $#rest )) && { violate user_token_dropped; break }
    (( index++ ))
  done

  local target=0
  [[ $rest[1] == run ]] && target=2
  for (( index = 1; index <= $#rest; index++ )); do
    [[ $rest[index] == -* ]] || continue
    (( target && index > target )) && continue
    (( $generated_flags[(Ie)$rest[index]] )) && continue
    violate flag_leaked
    break
  done
}

check_wrapper() {
  (( wrc == rc )) || violate wrapper_exit
  [[ $werr == $err ]] || violate wrapper_stderr
  (( rc == 0 )) || return
  [[ $mapfile[$STUB_LOG] == "${(j: :)${(@qq)executed}}" ]] || violate wrapper_byte_exact
}

check_case() {
  if (( ! $typed_pms[(Ie)$typed] )); then
    check_usage
    return
  fi

  if [[ $typed == (npx|bunx|pnpx) || $typed:$args[1] == (npm:(exec|x)|bun:x|(pnpm|yarn):dlx) ]]; then
    (( rc == 0 )) && [[ -z $err ]] || violate exec_not_passed
  fi

  if (( rc == 1 )); then
    check_refusal
  elif (( rc != 0 )); then
    violate exit_code
  elif [[ -z $err ]]; then
    check_passthrough
  elif [[ $err == "detour: $typed → "* ]]; then
    check_translation
  else
    violate stray_stderr
  fi

  check_wrapper
}

started=$EPOCHREALTIME
for (( i = 1; i <= iterations; i++ )); do
  case_seed=$rng
  build_fixture
  generate_argv
  run_case
  check_case
done

for name in ${(ok)violations}; do
  print -r -- "$name: $violations[$name] cases, shortest: $shortest[$name]"
done
printf 'fuzz: %d iterations from FUZZ_SEED=%d in %.1fs\n' $iterations $first_seed $(( EPOCHREALTIME - started ))
(( ! $#violations ))
