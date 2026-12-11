#!/usr/bin/env bash
set -euo pipefail

tool_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
mobile_dir="$(cd "$tool_dir/.." && pwd)"
requested_device=""
config_file="config/development.json"
attach=false

usage() {
  cat <<'HELP'
Launch Rencontre on an iOS simulator.

Usage: ./tool/run_ios_simulator.sh [--device UUID_OR_NAME] [--config FILE] [--attach]

Defaults to a booted simulator, or the first available iPhone. Relative config
paths are resolved from mobile/. Set FLUTTER_BIN if Flutter is not on PATH.
--attach connects Flutter after launch for hot reload and debugger support.
HELP
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --device|--config)
      if [[ $# -lt 2 ]]; then usage >&2; exit 2; fi
      if [[ "$1" == --device ]]; then requested_device="$2"; else config_file="$2"; fi
      shift 2 ;;
    --attach) attach=true; shift ;;
    --help|-h) usage; exit 0 ;;
    *) usage >&2; exit 2 ;;
  esac
done

if [[ "$(uname -s)" != Darwin ]]; then
  echo "iOS simulators require macOS and Xcode." >&2
  exit 1
fi

flutter_bin="${FLUTTER_BIN:-}"
if [[ -z "$flutter_bin" ]]; then flutter_bin="$(command -v flutter || true)"; fi
if [[ -z "$flutter_bin" && -x "$mobile_dir/.fvm/flutter_sdk/bin/flutter" ]]; then
  flutter_bin="$mobile_dir/.fvm/flutter_sdk/bin/flutter"
fi
if [[ -z "$flutter_bin" && -f "$mobile_dir/ios/Flutter/Generated.xcconfig" ]]; then
  sdk_root="$(sed -n 's/^FLUTTER_ROOT=//p' "$mobile_dir/ios/Flutter/Generated.xcconfig" | head -n 1)"
  if [[ -x "$sdk_root/bin/flutter" ]]; then flutter_bin="$sdk_root/bin/flutter"; fi
fi
if [[ -z "$flutter_bin" || ! -x "$flutter_bin" ]]; then
  echo "Flutter was not found. Add Flutter to PATH or set FLUTTER_BIN to its executable." >&2
  exit 1
fi

if [[ "$config_file" != /* ]]; then config_file="$mobile_dir/$config_file"; fi
if [[ ! -f "$config_file" ]]; then
  echo "Missing configuration: $config_file" >&2
  echo "Copy config/development.example.json to config/development.json and fill in the public settings." >&2
  exit 1
fi

selection="$(xcrun simctl list devices available --json | python3 "$tool_dir/select_ios_simulator.py" "$requested_device")"
IFS=$'\t' read -r device_id device_state device_name <<< "$selection"
echo "Launching on $device_name ($device_id)"
if [[ "$device_state" != Booted ]]; then xcrun simctl boot "$device_id"; fi
xcrun simctl bootstatus "$device_id" -b
developer_dir="${DEVELOPER_DIR:-$(xcode-select -p)}"
xcode_contents="$(cd "$developer_dir/.." && pwd)"
if [[ -d "$xcode_contents/Applications/DeviceHub.app" ]]; then
  # Xcode 27 replaces the standalone Simulator application with Device Hub.
  open -a "$xcode_contents/Applications/DeviceHub.app"
elif [[ -d "$developer_dir/Applications/Simulator.app" ]]; then
  open -a "$developer_dir/Applications/Simulator.app" --args -CurrentDeviceUDID "$device_id"
elif [[ -d "$xcode_contents/Applications/Simulator.app" ]]; then
  open -a "$xcode_contents/Applications/Simulator.app" --args -CurrentDeviceUDID "$device_id"
else
  echo "No simulator window application was found in the selected Xcode installation." >&2
  exit 1
fi

cd "$mobile_dir"
"$flutter_bin" pub get --enforce-lockfile
# A generic build succeeds on Xcode versions where Flutter's concrete
# -destination invocation rejects otherwise available simulator devices.
"$flutter_bin" build ios --simulator --debug --no-pub --dart-define-from-file="$config_file"
xcrun simctl install "$device_id" "$mobile_dir/build/ios/iphonesimulator/Runner.app"
# Capture the URL directly: simulator mDNS discovery can miss an app that
# starts before flutter attach (the VS Code prelaunch-task flow).
service_info="$mobile_dir/.dart_tool/ios-vm-service.json"
rm -f "$service_info"
launch_result="$(xcrun simctl launch --terminate-running-process "$device_id" fr.muslimenfrance.rencontre)"
echo "$launch_result"
app_pid="${launch_result##*: }"
python3 - "$service_info" "$device_id" "$app_pid" <<'PYTHON'
import json
from pathlib import Path
import re
import subprocess
import sys
import time

output = Path(sys.argv[1])
device_id, app_pid = sys.argv[2:]
if not app_pid.isdigit():
    sys.exit("Could not determine the launched app PID.")
deadline = time.monotonic() + 30
while time.monotonic() < deadline:
    logs = subprocess.run(
        ["xcrun", "simctl", "spawn", device_id, "log", "show", "--last", "2m",
         "--style", "compact", "--predicate", f"processIdentifier == {app_pid}"],
        capture_output=True, text=True, timeout=10,
    )
    match = re.search(r"The Dart VM service is listening on (http://[^\s]+)", logs.stdout)
    if match:
        output.write_text(json.dumps({"uri": match.group(1)}))
        sys.exit(0)
    time.sleep(1)
sys.exit("No Dart VM service URL after 30 seconds. Check the simulator app logs and relaunch the app.")
PYTHON
echo "Rencontre is running on $device_name."
echo "Select $device_name in Device Hub / Simulator to view the app."

if [[ "$attach" == true ]]; then
  service_uri="$(python3 -c 'import json, sys; print(json.load(open(sys.argv[1]))["uri"])' "$service_info")"
  # build ios compiles without widget-creation tracking in this SDK. The
  # attach compiler must match or reload can call incompatible constructors.
  exec "$flutter_bin" attach -d "$device_id" --debug-url "$service_uri" --no-track-widget-creation
fi
