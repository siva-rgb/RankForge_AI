#!/usr/bin/env bash
# NetworkPolicy + secrets check (F0.7): proves the namespace walls with real traffic.
#   bash deploy/checks/netpol.sh local
# Starts throwaway busybox pods, tries connections that must succeed and must fail,
# then checks that k3s encrypts Secrets at rest. Removes its pods when done.
set -euo pipefail
export MSYS_NO_PATHCONV=1   # Git Bash: don't turn "/tmp" in pod commands into a Windows path

ENV="${1:-}"
[ "$ENV" = local ] || { echo "usage: netpol.sh local   (staging/prod: task G1)" >&2; exit 2; }
k() { kubectl --context k3d-rankforge "$@"; }

IMG=busybox:1.36
LABEL=rankforge.io/check=netpol
cleanup() { k delete pod -A -l "$LABEL" --grace-period=0 --force >/dev/null 2>&1 || true; }
trap cleanup EXIT
cleanup   # leftovers from an earlier interrupted run

# target <ns> <name> <ports...>: a pod that answers "ok" over HTTP on each port.
target() {
  local ns=$1 name=$2; shift 2
  local cmd='echo ok > /tmp/index.html'
  for p in "$@"; do cmd="$cmd; httpd -p $p -h /tmp"; done
  k -n "$ns" run "$name" --image=$IMG --restart=Never -l "$LABEL" --command -- sh -c "$cmd; sleep 600"
}
# client <ns> <name>: a pod that just waits, so we can run wget inside it.
client() { k -n "$1" run "$2" --image=$IMG --restart=Never -l "$LABEL" --command -- sleep 600; }

target data np-data 5432 8080
target app  np-app  8080
client app     np-client
client sandbox np-client
client workers np-client
client ml      np-client

for ns in data app sandbox workers ml; do k -n "$ns" wait --for=condition=Ready pod -l "$LABEL" --timeout=120s >/dev/null; done
ip() { k -n "$1" get pod "$2" -o jsonpath='{.status.podIP}'; }
DATA_IP=$(ip data np-data); APP_IP=$(ip app np-app)
sleep 5   # give kube-router a moment to program the rules for the new pods

# reach <ns> <pod> <ip> <port>: succeeds if that pod gets "ok" back within 3 seconds.
# reach <ns> <pod> <host> <port|dns>: prints "open" or "closed". Empty output = the probe itself broke.
reach() {
  local cmd="wget -q -T 3 -O /dev/null http://$3:$4/"
  [ "$4" = dns ] && cmd="timeout 5 nslookup $3"
  k -n "$1" exec "$2" -- sh -c "$cmd >/dev/null 2>&1 && echo open || echo closed" 2>/dev/null || true
}
fails=0
allow() { r=$(reach "$@"); if [ "$r" = open ];   then echo "  ok    ALLOW $1 -> $3:$4"; else echo "  FAIL  expected ALLOW $1 -> $3:$4 (got: ${r:-probe error})"; fails=$((fails+1)); fi; }
deny()  { r=$(reach "$@"); if [ "$r" = closed ]; then echo "  ok    DENY  $1 -> $3:$4"; else echo "  FAIL  expected DENY  $1 -> $3:$4 (got: ${r:-probe error})"; fails=$((fails+1)); fi; }


echo "netpol.sh: traffic checks"
allow data np-data 127.0.0.1 5432         # self-check: targets are listening
allow data np-data 127.0.0.1 8080
allow app  np-app  127.0.0.1 8080

allow app     np-client "$DATA_IP" 5432   # 1. app may reach the database port
deny  app     np-client "$DATA_IP" 8080   # 2. ...but no other port in data
deny  sandbox np-client "$DATA_IP" 5432   # 3. sandbox may not reach data
allow app     np-client "$APP_IP"  8080   # 4. control: an unrestricted path works

# 5. sandbox -> app:8080 must be DENIED     (sandbox has no egress)
# 6. data -> app:8080 must be DENIED        (data egress is DNS only; run it from the np-data pod)
deny sandbox   np-client "$APP_IP" 8080

deny data      np-data "$APP_IP" 8080


allow workers np-client "$DATA_IP" 5432   # 7. workers is the second allowed namespace
deny  ml      np-client "$DATA_IP" 5432   # 8. ml has no rules of its own, so only data's wall can block it

allow data    np-data   kubernetes.default.svc.cluster.local dns   # 9. data may look up names
deny  sandbox np-client kubernetes.default.svc.cluster.local dns   # 10. sandbox may not

echo "netpol.sh: secrets encryption"
if docker exec k3d-rankforge-server-0 k3s secrets-encrypt status 2>/dev/null | grep -q 'Encryption Status: Enabled'; then
  echo "  ok    Secrets are encrypted at rest"
else
  echo "  FAIL  Secrets encryption is not enabled"; fails=$((fails+1))
fi

[ "$fails" -eq 0 ] || { echo "netpol.sh: $fails check(s) failed" >&2; exit 1; }
echo "netpol.sh: ok (all network walls hold; Secrets encrypted at rest)"

