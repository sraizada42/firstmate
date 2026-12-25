. "$1"; tool="$ROOT/bin/fm-contributions.sh"
home=$(new_home snap); forge_home "$home"; wrap_forge "$home"
printf 'checks-403\n' > "$home/forge/fault"; with_home "$home" "$tool" poll >/dev/null
echo "## fm-contributions.sh snapshot (home coverage view) under checks-403, open PR"
with_home "$home" "$tool" snapshot | jq -c '{summary:(.summary // .|del(.rows?)), rows:[(.rows // [])[] | {url,actor,reason,checked,checks_unmeasured,missing_verdicts}]}'
echo "## bearings rendered (non-JSON) contribution lines"
PATH="$home/fakebin:$PATH" FM_HOME="$home" FM_ROOT_OVERRIDE="$ROOT" FM_STATE_OVERRIDE="$home/state" FM_DATA_OVERRIDE="$home/data" FM_CONFIG_OVERRIDE="$home/config" FM_BEARINGS_NOW="$NOW" "$ROOT/bin/fm-bearings-snapshot.sh" 2>&1 | grep -i -A3 contribution | head -20
for st in merged; do for f in "" checks-403; do
home=$(new_home "mv-$st-${f:-ok}"); forge_home "$home"; wrap_forge "$home"; printf '%s\n' "$st" > "$home/forge/state"; printf '%s\n' "$f" > "$home/forge/fault"
with_home "$home" "$tool" poll >/dev/null; echo "## $st fault=[${f}] bearings: $(bearings "$home" | jq -c '.contributions|{missing_verdicts,complete,checks_unmeasured}')"
done; done
