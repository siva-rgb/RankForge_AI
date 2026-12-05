#!/usr/bin/env bash
# Alert check (F0.8): proves an alert really reaches the team's Discord channel.
#   bash deploy/checks/alert.sh local        (staging/prod: task G1)
#   1. Alertmanager routes RankForge alerts to Discord, the test alert to discord-test, Watchdog to nowhere.
#   2. Prometheus has the 4 RankForge rules loaded and is scraping Postgres.
#   3. Prometheus delivers to Alertmanager: the always-firing Watchdog alert is there.
#   4. A test alert is delivered to Discord: successful requests rise and failed requests don't.
# Each run posts one test message in #alerts, named RankForgeAlertTest (no "resolved" message).
set -euo pipefail

ENV="${1:-}"
[ "$ENV" = local ] || { echo "usage: alert.sh local   (staging/prod: task G1)" >&2; exit 2; }
k()   { kubectl --context k3d-rankforge -n observability "$@"; }
ok()  { echo "ok   $*"; }
die() { echo "FAIL $*" >&2; exit 1; }

AM="$(k get pod -l app.kubernetes.io/name=alertmanager -o jsonpath='{.items[0].metadata.name}' 2>/dev/null || true)"
PROM="$(k get pod -l app.kubernetes.io/name=prometheus -o jsonpath='{.items[0].metadata.name}' 2>/dev/null || true)"
[ -n "$AM" ] && [ -n "$PROM" ] || die "Alertmanager or Prometheus pod not found (run deploy/local/up.sh)"

amtool() { k exec "$AM" -c alertmanager -- amtool --alertmanager.url=http://localhost:9093 "$@"; }
promql() { k exec "$PROM" -c prometheus -- promtool query instant http://localhost:9090 "$1"; }
# Alertmanager's own Discord HTTP request counters, printed as "<succeeded> <failed>".
# Requests, not notifications_total: that one rises before each attempt, even one Discord rejects.
# Returns non-zero (no output) if the metrics can't be read, so a broken read never looks like "0 0".
counters() {
  local m
  m="$(k exec "$AM" -c alertmanager -- wget -qO- http://localhost:9093/metrics)" || return 1
  awk '
    /^alertmanager_notification_requests_total\{integration="discord"/        { t += $2; n++ }
    /^alertmanager_notification_requests_failed_total\{integration="discord"/ { f += $2; n++ }
    END { if (n < 2) exit 1; print t - f, f }' <<<"$m"
}

# 1. Routing.
[ "$(amtool config routes test alertname=PostgresDown)" = discord ] || die "alerts are not routed to the discord receiver"
[ "$(amtool config routes test alertname=RankForgeAlertTest)" = discord-test ] || die "the test alert is not routed to discord-test"
[ "$(amtool config routes test alertname=Watchdog)" = null ] || die "Watchdog is not routed to the null receiver"
ok "routing: alerts -> discord, test alert -> discord-test, Watchdog -> null"

# 2. Rules and scrape. Query into a variable first, so a failed kubectl exec says why.
out="$(promql 'sum(prometheus_rule_group_rules{rule_group=~".*;rankforge[.].*"})')" || die "cannot query Prometheus"
rules="$(sed -n 's/.*=> \([0-9]*\) @.*/\1/p' <<<"$out")"
[ "$rules" = 4 ] || die "expected 4 RankForge rules loaded, found ${rules:-none}"
out="$(promql 'up{job="observability/postgres"} == 1')" || die "cannot query Prometheus"
grep -q 'pod=' <<<"$out" || die "Prometheus is not scraping Postgres (PodMonitor or NetworkPolicy 8)"
ok "4 RankForge rules loaded; Postgres scraped"

# 3. Prometheus -> Alertmanager.
out="$(amtool alert query alertname=Watchdog -o simple)" || die "cannot query Alertmanager"
grep -q Watchdog <<<"$out" || die "Watchdog missing: Prometheus is not delivering alerts to Alertmanager"
ok "Prometheus delivers alerts to Alertmanager (Watchdog present)"

# 4. Alertmanager -> Discord.
out="$(counters)" || die "cannot read Alertmanager's Discord counters"
read -r sent0 failed0 <<<"$out"
RUN="$(date +%s)"   # a new label value each run, so Alertmanager never treats it as an already-sent duplicate

# ---- YOUR PART A ---------------------------------------------------------------------------
# Send the test alert with amtool (the function above), and make it end by itself after 2 minutes.
#   - alert name RankForgeAlertTest, labels severity=info and run=$RUN
#   - annotation summary: something that tells the reader it is a test from alert.sh and needs no action
#   - --end=<UTC time 2 minutes from now, format 2026-12-05T10:21:20Z>   (hint: date -u -d '+2 min' +...)
#   - if amtool fails: die "cannot send the test alert"
# ---------------------------------------------------------------------------------------------
NOW="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
END="$(date -u -d '+2 min' +%Y-%m-%dT%H:%M:%SZ)"   # Alertmanager resolves the alert by itself at this time
amtool alert add RankForgeAlertTest severity=info run="$RUN" \
  --annotation='summary="Test from deploy/checks/alert.sh - no action needed"' \
  --start="$NOW" --end="$END" >/dev/null || die "cannot send the test alert"

# ---- YOUR PART B ---------------------------------------------------------------------------
# Wait up to 120 s (group_wait is 30 s), checking every 5 s with: read -r sent failed < <(counters)
#   - failed > failed0           -> die "Discord delivery failed (...)"   (stop at once, don't wait)
#   - sent > sent0               -> leave the loop
#   - 120 s passed without that  -> die "test alert not delivered to Discord within 120s"
# After the loop: ok "test alert delivered to Discord after <N>s (sent <sent0> -> <sent>, 0 new failures)"
# ---------------------------------------------------------------------------------------------
t0=$(date +%s)
while :; do
  out="$(counters)" || die "cannot read Alertmanager's Discord counters"
  read -r sent failed <<<"$out"
  # Failure first: if Discord rejects it, stop now with the reason, don't wait 2 minutes.
  (( failed <= failed0 )) || die "Discord delivery failed (failed $failed0 -> $failed; see: kubectl -n observability logs $AM -c alertmanager)"
  (( sent <= sent0 )) || break   # the sent counter rose: Discord accepted the message
  (( $(date +%s) - t0 < 120 )) || die "test alert not delivered to Discord within 120s (sent still $sent)"
  sleep 5
done
ok "test alert delivered to Discord after $(( $(date +%s) - t0 ))s (sent $sent0 -> $sent, 0 new failures)"


echo "alert.sh: ok (alerts reach Discord)"
