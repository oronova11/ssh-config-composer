#!/usr/bin/env bash
set -euo pipefail

ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
TMP=$(mktemp -d)
cleanup() { rm -rf "$TMP"; }
trap cleanup EXIT

mkdir -p "$TMP/fragments"
cat > "$TMP/fragments/00-base.conf" <<'EOF'
Host *
    ServerAliveInterval 15
EOF
cat > "$TMP/fragments/10-lab.conf" <<'EOF'
Host lab-*
    User researcher
EOF
cat > "$TMP/ssh-config.toml" <<'EOF'
[output]
path = "build/ssh_config"
header = "# test header"

[[fragment]]
name = "base"
path = "fragments/00-base.conf"
required = true

[[fragment]]
name = "lab"
path = "fragments/10-lab.conf"
required = false
EOF

"$ROOT/bin/ssh-config-build" --config "$TMP/ssh-config.toml" --root "$TMP" --check > "$TMP/check.out"
grep -q 'ok: base' "$TMP/check.out"
grep -q 'ok: lab' "$TMP/check.out"

"$ROOT/bin/ssh-config-build" --config "$TMP/ssh-config.toml" --root "$TMP" > "$TMP/build.out"
grep -q 'wrote ' "$TMP/build.out"
grep -q '# test header' "$TMP/build/ssh_config"
grep -q '# fragment: base' "$TMP/build/ssh_config"
grep -q '# fragment: lab' "$TMP/build/ssh_config"
base_line=$(grep -n '# fragment: base' "$TMP/build/ssh_config" | cut -d: -f1)
lab_line=$(grep -n '# fragment: lab' "$TMP/build/ssh_config" | cut -d: -f1)
[[ $base_line -lt $lab_line ]]

cat > "$TMP/ssh-config.toml" <<'EOF'
[output]
path = "build/ssh_config"

[[fragment]]
name = "missing"
path = "fragments/missing.conf"
required = true
EOF
if "$ROOT/bin/ssh-config-build" --config "$TMP/ssh-config.toml" --root "$TMP" --check > "$TMP/missing.out" 2>&1; then
  echo 'expected missing required fragment to fail' >&2
  exit 1
fi
grep -q 'missing required fragment' "$TMP/missing.out"
echo 'all tests passed'
