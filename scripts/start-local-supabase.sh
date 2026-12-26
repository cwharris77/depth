#!/usr/bin/env bash
set -euo pipefail

repo_root="$(git rev-parse --show-toplevel)"
umask 077
stack_status="$(supabase --workdir "$repo_root/backend" start --output-format json)"
connection="$(jq -ce '.env | {API_URL, MAILPIT_URL, ANON_KEY, SERVICE_ROLE_KEY} | select(all(.[]; type == "string" and length > 0))' <<< "$stack_status")"
api_url="$(jq -r .API_URL <<< "$connection")"
publishable_key="$(jq -er '.env.PUBLISHABLE_KEY | strings | select(length > 0)' <<< "$stack_status")"
printf '%s\n' "$connection" > "$repo_root/.local-supabase.json"
printf 'SUPABASE_URL = %s\nSUPABASE_PUBLISHABLE_KEY = %s\n' \
  "${api_url/http:\/\//http:\/\$()\/}" "$publishable_key" > "$repo_root/xcconfig/LocalSupabase.xcconfig"
printf 'Local Supabase API is ready at %s\n' "$api_url"
