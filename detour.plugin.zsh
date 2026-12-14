() {
  local bin=${${(%):-%x}:A:h}/bin pm
  (( $path[(Ie)$bin] )) || path=($bin $path)

  for pm in npm npx bun bunx pnpm pnpx yarn; do
    functions[$pm]='
      emulate -L zsh
      local out
      out=$(detour $funcstack[1] "$@") || return
      local -a cmd=("${(@0)out}")
      if [[ $cmd[1] != bun* ]] && (( $+functions[nvm] && ! $+functions[nvm_version] )); then
        nvm --version >/dev/null 2>&1
        source ${commands[detour]:A:h:h}/detour.plugin.zsh
      fi
      command "${cmd[@]}"
    '
  done
}
