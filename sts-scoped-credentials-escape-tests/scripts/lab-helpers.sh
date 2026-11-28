#!/bin/bash
# Helpers used to test STS GetScopedCredentials from the lab workspace.
# Source this file: . ./lab-helpers.sh
#
# Why curl instead of the AWS CLI: when this lab was run (2026-11-28), the
# AWS CLI in the Amazon Linux 2023 repo (2.33.0) had no `sts get-scoped-credentials`
# command. If your CLI has it, use it. This signs the documented query API call
# (Action=GetScopedCredentials, Version=2011-06-15) with SigV4 against the
# REGIONAL endpoint. The operation is not available on the global STS endpoint.
#
# Requires: curl >= 7.75 (--aws-sigv4), AWS CLI v2 (to export the role credentials).

R=${AWS_DEFAULT_REGION:-us-east-1}

# base: export the instance role's temporary credentials as environment variables.
base() { eval "$(aws configure export-credentials --format env)"; }

# scope POLICY_JSON [DURATION_SECONDS]
# Calls GetScopedCredentials with the current credentials (or with PK/PS/PT when set,
# to chain a second or third layer). Stores the result in SC_AK / SC_SK / SC_TK.
# IMPORTANT: do not pipe the output of scope into another command. A pipeline runs in
# a subshell and the SC_* variables are lost. Redirect to a file instead:
#   scope "$P" 900 > /tmp/scope.out
scope() {
  local P="$1" D="$2"
  local A=(--data-urlencode Action=GetScopedCredentials --data-urlencode Version=2011-06-15)
  [ -n "$P" ] && A+=(--data-urlencode "Policy=$P")
  [ -n "$D" ] && A+=(--data-urlencode "DurationSeconds=$D")
  local K=${PK:-$AWS_ACCESS_KEY_ID} S=${PS:-$AWS_SECRET_ACCESS_KEY} T=${PT:-$AWS_SESSION_TOKEN}
  X=$(curl -s "${A[@]}" --aws-sigv4 "aws:amz:$R:sts" --user "$K:$S" \
        -H "x-amz-security-token: $T" "https://sts.$R.amazonaws.com/")
  echo "$X" > /tmp/last.xml
  SC_AK=$(echo "$X" | sed -n 's/.*<AccessKeyId>\([^<]*\)<.*/\1/p')
  SC_SK=$(echo "$X" | sed -n 's/.*<SecretAccessKey>\([^<]*\)<.*/\1/p')
  SC_TK=$(echo "$X" | sed -n 's/.*<SessionToken>\([^<]*\)<.*/\1/p')
  echo "$X" | grep -o '<Code>[^<]*</Code>\|<Message>[^<]*</Message>\|<ScopedPoliciesCount>[^<]*</ScopedPoliciesCount>\|<Expiration>[^<]*</Expiration>'
}

# chain: make the last scoped credentials the parent for the next scope call.
chain() { PK=$SC_AK; PS=$SC_SK; PT=$SC_TK; }

# sc COMMAND...: run a command with the scoped credentials.
# If SC_AK is empty (the scope call failed), fail loudly instead of silently falling
# back to the instance role, which would give a false "success".
sc() {
  [ -n "$SC_AK" ] || { echo "sc: no scoped credentials (did the scope call fail?)" >&2; return 1; }
  AWS_ACCESS_KEY_ID=$SC_AK AWS_SECRET_ACCESS_KEY=$SC_SK AWS_SESSION_TOKEN=$SC_TK "$@"
}
