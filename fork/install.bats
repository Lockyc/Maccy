#!/usr/bin/env bats
# The installer's one-time import decision (fork-only; `just gate` runs it).

setup() {
  root=$(mktemp -d)
  # Through the installer's own overrides: sourcing it assigns old_data/new_data/import_marker from them.
  export MACCY_OLD_DATA="$root/old/Data/Library" MACCY_NEW_DATA="$root/new/Data/Library"
  export MACCY_IMPORT_MARKER="$root/installer/import-pending"
  old_data=$MACCY_OLD_DATA
  new_data=$MACCY_NEW_DATA
  # shellcheck source=/dev/null
  source "$BATS_TEST_DIRNAME/../install.sh"
}

teardown() { rm -rf "$root"; }

@test "imports on a first install: old history, no new container" {
  mkdir -p "$old_data/Application Support/Maccy"
  needs_import
}

@test "no import without old history (a stranger's first install)" {
  run needs_import
  [ "$status" -ne 0 ]
}

@test "no import once the new container holds its own data" {
  mkdir -p "$old_data/Application Support/Maccy" "$new_data/Application Support/Maccy"
  run needs_import
  [ "$status" -ne 0 ]
}

@test "an import that stopped partway is retried" {
  mkdir -p "$old_data/Application Support/Maccy" "$new_data" "$(dirname "$import_marker")"
  touch "$import_marker"
  needs_import
}

@test "a run stopped after the launch created the container, before the copy, is retried" {
  # The hidden launch made the container and an empty store; the marker was written first.
  mkdir -p "$old_data/Application Support/Maccy" "$new_data/Application Support/Maccy" "$(dirname "$import_marker")"
  touch "$import_marker"
  needs_import
}

@test "the import hands defaults the new domain and the old plist as two arguments, then clears the marker" {
  mkdir -p "$old_data/Application Support/Maccy" "$old_data/Preferences" "$new_data/Application Support"
  echo history > "$old_data/Application Support/Maccy/Storage.sqlite"
  touch "$old_data/Preferences/org.p0deje.Maccy.plist"
  calls="$root/defaults-calls"
  open() { :; }
  pgrep() { return 1; }
  pkill() { :; }
  defaults() { printf '%s\n' "$#" "$@" > "$calls"; }
  import_old_data
  [ "$(sed -n 1p "$calls")" = 3 ]
  [ "$(sed -n 2p "$calls")" = import ]
  [ "$(sed -n 3p "$calls")" = "$new_data/Preferences/com.lockyc.maccy" ]
  [ "$(sed -n 4p "$calls")" = "$old_data/Preferences/org.p0deje.Maccy.plist" ]
  [ -f "$new_data/Application Support/Maccy/Storage.sqlite" ]
  [ ! -e "$import_marker" ]
}
