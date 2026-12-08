#!/usr/bin/env bash
# Exercise the real policy and broadcast receiver with a stateful fake platform.
# Called by every APK variant after PolicyConfig has been generated.
set -euo pipefail
fixtures=$1 source_dir=$2 calls=$3 disabled=$4 reenabled=$5
mkdir host-test-classes
mapfile -t fixture_sources < <(find "$fixtures" -name '*.java' | sort)
javac -encoding UTF-8 -d host-test-classes "${fixture_sources[@]}" \
  "$source_dir/io/github/jedarden/agentphoneguard/PolicyConfig.java" \
  "$source_dir/io/github/jedarden/agentphoneguard/PolicyApplier.java" \
  "$source_dir/io/github/jedarden/agentphoneguard/BootReceiver.java"
java -cp host-test-classes io.github.jedarden.agentphoneguard.PolicyBehaviorTest \
  "$calls" "$disabled" "$reenabled"
