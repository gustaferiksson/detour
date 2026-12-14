() {
  local bin=${${(%):-%x}:A:h}/bin
  (( $path[(Ie)$bin] )) || path=($bin $path)
}
eval "$(detour init zsh)"
