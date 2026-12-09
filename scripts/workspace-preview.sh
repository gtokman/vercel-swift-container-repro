#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."

case "${1:-serve}" in
  setup) swift_args=(build --product HelloServer --force-resolved-versions -j 3) ;;
  serve) swift_args=(run --force-resolved-versions -j 3 HelloServer) ;;
  *) exit 2 ;;
esac

# The workspace ships Docker without systemd. Own the daemon only if we start it.
daemon=''
container="swift-preview-${UID}-$$"
cleanup() {
  docker stop -t 3 "$container" >/dev/null 2>&1 || true
  if [[ -n "$daemon" ]]; then
    sudo -n kill -TERM "$daemon" 2>/dev/null || true
    wait "$daemon" || true
  fi
}
trap cleanup EXIT
trap 'exit 143' TERM
trap 'exit 130' INT
if ! docker info >/dev/null 2>&1; then
  sudo -n dockerd --group=docker --iptables=false --ip6tables=false --bridge=none &
  daemon=$!
  for ((i=0; i<60; i++)); do
    docker info >/dev/null 2>&1 && break
    sudo -n kill -0 "$daemon" || exit 1
    sleep 1
  done
fi

docker run --rm --init --name "$container" --network=host \
  --user "$(id -u):$(id -g)" -e HOME=/tmp -e HOST=0.0.0.0 -e PORT=8080 \
  -v "$PWD:/work" -w /work swift:6.3-noble swift "${swift_args[@]}" &
wait $!
