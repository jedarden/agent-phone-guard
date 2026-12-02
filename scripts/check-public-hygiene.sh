#!/usr/bin/env bash
# Fails when tracked or about-to-be-committed content would publish details of a
# private deployment: private or overlay IP addresses, tailnet names, private
# keys, or any term in a private, untracked denylist.
#
# The denylist lives outside the repository so that the terms themselves are not
# published. Point PUBLIC_HYGIENE_DENYLIST at it, one fixed string per line
# (case-insensitive; '#' starts a comment). Set PUBLIC_HYGIENE_REQUIRE_DENYLIST=1
# to fail when it is missing.
#
# Output names only the file, line and rule, never the matched text.
set -euo pipefail
cd "$(git rev-parse --show-toplevel)"

denylist=${PUBLIC_HYGIENE_DENYLIST:-$HOME/.config/public-hygiene/agent-phone-guard.txt}
status=0

mapfile -d '' files < <(git ls-files -z --cached --others --exclude-standard)

generic_names=(private-ipv4-10 private-ipv4-192 private-ipv4-172 cgnat-overlay-ipv4 tailnet-name private-key)
generic_patterns=(
  '(^|[^0-9.])10\.[0-9]{1,3}\.[0-9]{1,3}\.[0-9]{1,3}([^0-9]|$)'
  '(^|[^0-9.])192\.168\.[0-9]{1,3}\.[0-9]{1,3}([^0-9]|$)'
  '(^|[^0-9.])172\.(1[6-9]|2[0-9]|3[01])\.[0-9]{1,3}\.[0-9]{1,3}([^0-9]|$)'
  '(^|[^0-9.])100\.(6[4-9]|[7-9][0-9]|1[01][0-9]|12[0-7])\.[0-9]{1,3}\.[0-9]{1,3}([^0-9]|$)'
  '\.ts\.net([^a-z0-9-]|$)'
  'BEGIN [A-Z ]*PRIVATE KEY'
)

report() { # file, rule
  local hits
  hits=$(grep -I -n -i -E -e "$3" -- "$1" 2>/dev/null | cut -d: -f1 | paste -sd, -) || true
  if [[ -n $hits ]]; then
    printf 'public-hygiene: %s line(s) %s: %s\n' "$1" "$hits" "$2" >&2
    status=1
  fi
}

for f in "${files[@]}"; do
  [[ -f $f ]] || continue
  [[ $f == scripts/check-public-hygiene.sh ]] && continue
  for i in "${!generic_patterns[@]}"; do
    report "$f" "${generic_names[$i]}" "${generic_patterns[$i]}"
  done
done

if [[ -r $denylist ]]; then
  n=0
  while IFS= read -r term || [[ -n $term ]]; do
    term=${term%%#*}
    term=${term#"${term%%[![:space:]]*}"}
    term=${term%"${term##*[![:space:]]}"}
    [[ -z $term ]] && continue
    n=$((n + 1))
    for f in "${files[@]}"; do
      [[ -f $f ]] || continue
      hits=$(grep -I -n -i -F -e "$term" -- "$f" 2>/dev/null | cut -d: -f1 | paste -sd, -) || true
      if [[ -n $hits ]]; then
        printf 'public-hygiene: %s line(s) %s: denylist term #%d\n' "$f" "$hits" "$n" >&2
        status=1
      fi
    done
  done < "$denylist"
elif [[ ${PUBLIC_HYGIENE_REQUIRE_DENYLIST:-0} == 1 ]]; then
  echo "public-hygiene: denylist $denylist not readable" >&2
  exit 1
else
  echo "public-hygiene: no denylist at $denylist; generic checks only" >&2
fi

if command -v secret-scanner >/dev/null 2>&1; then
  secret-scanner --worktree || status=1
fi

[[ $status == 0 ]] && echo "public-hygiene: ok (${#files[@]} files)"
exit "$status"
