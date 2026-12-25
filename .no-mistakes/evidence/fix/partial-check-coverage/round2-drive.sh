cd {run-worktree}/tests
. /tmp/claude-501/nmtest.eCsY/lib-tests.sh
tool="$ROOT/bin/fm-contributions.sh"
fleet() { with_home "$1" env FM_BEARINGS_NOW="$NOW" FM_SNAPSHOT_NOW="$NOW" "$ROOT/bin/fm-fleet-snapshot.sh" --secondmate-home-summary | jq -c '.contributions | {checked,checks_unmeasured,missing_verdicts,complete,proven_clear}'; }
view() { local h=$1 s="$1/data/delivery/contributions.json"
  echo "  record: $(jq -c '.records[0] | {error,state:.observation.state,checks_unmeasured:.observation.checks_unmeasured,absent_checks:.observation.absent_checks,pending:(.pending|length)}' $s)"
  echo "  pending stdout: $(with_home $h "$tool" pending 2>$h/warn | jq -c '[.[]|{author,url}]')"
  echo "  pending stderr: $(cat $h/warn)"
  echo "  bearings: $(bearings $h | jq -c '.contributions | {checked,checks_unmeasured,missing_verdicts,complete,proven_clear,counts}')"
  echo "  fleet home summary: $(fleet $h)"; }
step() { printf '%s\n' "$2" > "$1/forge/fault"; echo "$ poll  [fake GitHub fault: ${2:-none}]"; out=$(with_home "$1" "$tool" poll); echo "  poll rc=$? stdout: $out"; view "$1"; }
mk() { h=$(new_home "$1"); forge_home $h; wrap_forge $h; printf '[{"id":12,"user":{"login":"maintainer"},"author_association":"OWNER","body":"Please clarify","html_url":"https://github.com/o/r/pull/8#issuecomment-12","updated_at":"2026-09-16T08:01:00Z"}]\n' > $h/forge/comments.json; }
echo "=== S1/S3/S4: open PR 8 measured, then check-runs 403, 404, then recovery"
mk open; step $h ""; step $h checks-403; step $h checks-404; step $h ""
echo "=== S5: adversarial faults that must stay failures"
for f in checks-limit reviews-403 both-403; do step $h $f; done
echo "=== S6: check-runs timeout (rc 124) leaves record untouched"
: > $h/forge/fault; with_home $h "$tool" poll >/dev/null; cp $h/data/delivery/contributions.json $h/prior.json
printf 'checks-timeout\n' > $h/forge/fault; out=$(with_home $h "$tool" poll); echo "  poll stdout: '$out'"; cmp -s $h/prior.json $h/data/delivery/contributions.json && echo "  record unchanged: yes" || echo "  record unchanged: NO"
for st in merged closed; do
echo "=== S7: $st PR polled during the check-runs gap vs control without gap"
mk gap-$st; step $h ""; printf '%s\n' $st > $h/forge/state; step $h checks-403
mk ctl-$st; step $h ""; printf '%s\n' $st > $h/forge/state; step $h ""
done
