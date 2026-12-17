#!/bin/sh
# What moved since the relevés that measured the other subjects: the AI
# providers and Hugging Face (relevé 2), the mail (relevé 3). Compares the
# organisations of today's files with those of that relevé's day, and prints
# the object the page reads from its meta, under "autres".
#
#   ./autres.sh DATE AI_RELEVE:AI_DATE MAIL_RELEVE:MAIL_DATE
#   ./autres.sh 2026-12-17 2:2026-11-02 3:2026-12-08
#
# Only what each script measures the same way both times. Mail: the policies
# read from DNS and HTTPS (mail.sh), not the hybrid on port 25, which is
# measured from the server.
set -eu
cd "$(dirname "$0")"
d=${1:?usage: ./autres.sh DATE N:AI_DATE N:MAIL_DATE}
ai=${2:?usage}; mail=${3:?usage}
jq -n \
    --slurpfile aiOld "results/${ai#*:}.ai.jsonl" --slurpfile aiNew "results/$d.ai.jsonl" \
    --slurpfile hfOld "results/${ai#*:}.hf.jsonl" --slurpfile hfNew "results/$d.hf.jsonl" \
    --slurpfile mOld "results/${mail#*:}.mail.jsonl" --slurpfile mNew "results/$d.mail.jsonl" \
    --argjson aiN "${ai%%:*}" --arg aiD "${ai#*:}" --argjson mN "${mail%%:*}" --arg mD "${mail#*:}" '
    def by($l; f): $l | map({(.host): f}) | add;
    def has: (. // []) | length > 0;
    def models: (. // []) | map(.models // 0) | add // 0;
    # Mail: imposed when MTA-STS enforces or DANE pins the exchanger.
    def imposes: .mtasts == "enforce" or .dane == true;
    by($aiOld; .ai // []) as $ao | by($hfOld; .hf) as $ho | by($mOld; .mail) as $mo
    | {
        ia: {
            releve: $aiN, date: $aiD, sur: ($aiNew | length),
            avant: ($aiOld | map(select(.ai | has)) | length),
            maintenant: ($aiNew | map(select(.ai | has)) | length),
            portes: [$aiNew[] | (.ai // []) as $n | ($ao[.host] // []) as $o
                | select($n != $o) | {host, ouvert: ($n - $o), ferme: ($o - $n)}]
        },
        hf: {
            avant: ($hfOld | map(select(.hf | has)) | length),
            maintenant: ($hfNew | map(select(.hf | has)) | length),
            modeles: [$hfNew[] | select(.hf != null and $ho[.host] != null)
                | {host, avant: ($ho[.host] | models), maintenant: (.hf | models)} | select(.avant != .maintenant)]
        },
        courriel: {
            releve: $mN, date: $mD,
            impose: {avant: ($mOld | map(select(.mail | imposes)) | length), maintenant: ($mNew | map(select(.mail | imposes)) | length)},
            reject: {avant: ($mOld | map(select(.mail.dmarc == "reject")) | length), maintenant: ($mNew | map(select(.mail.dmarc == "reject")) | length)},
            portes: [$mNew[] | .host as $h | .mail as $n | $mo[$h] as $o | select($o != null)
                | [["mtasts", "MTA-STS"], ["dane", "DANE"], ["dnssec", "DNSSEC"], ["dmarc", "DMARC"], ["spf", "SPF"]]
                | map(.[0] as $k | select($n[$k] != $o[$k]) | {quoi: .[1], avant: $o[$k], maintenant: $n[$k]})
                | select(length > 0) | {host: $h, changes: .}]
        }
    }'
