#!/bin/sh
# Vai no app como Contents/MacOS/utas-scan e chama o binário desta máquina.
# São dois binários, e não um universal, porque o lipo faz o executável do
# `dart compile exe` perder o código Dart ("is not an AOT snapshot").

# O comando costuma ser um link em /usr/local/bin: segue até o arquivo real.
alvo=$0
while [ -h "$alvo" ]; do
  link=$(readlink "$alvo")
  case $link in
    /*) alvo=$link ;;
    *) alvo=$(dirname "$alvo")/$link ;;
  esac
done
pasta=$(cd "$(dirname "$alvo")" && pwd -P) || exit 1

case $(uname -m) in
  arm64) exec "$pasta/utas-scan-arm64" "$@" ;;
  *) exec "$pasta/utas-scan-x86_64" "$@" ;;
esac
