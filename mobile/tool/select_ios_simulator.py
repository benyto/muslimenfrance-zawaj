"""Select an available simulator from `simctl list devices available --json`."""
import json
import sys


def select_device(inventory, requested=""):
    devices = [
        device
        for group in inventory.get("devices", {}).values()
        for device in group
        if device.get("isAvailable", False)
    ]
    if requested:
        matches = [device for device in devices if device["udid"] == requested]
        if not matches:
            matches = [device for device in devices if device["name"] == requested]
        if len(matches) != 1:
            choices = "\n".join(f'  {device["name"]}: {device["udid"]}' for device in (matches or devices))
            raise ValueError(f"Choose an available simulator by its unique UUID:\n{choices}")
        return matches[0]
    for device in devices:
        if device["state"] == "Booted":
            return device
    for device in devices:
        if device["name"].startswith("iPhone"):
            return device
    if devices:
        return devices[0]
    raise ValueError("No available simulator. Install an iOS simulator runtime in Xcode Settings > Components.")


if __name__ == "__main__":
    try:
        device = select_device(json.load(sys.stdin), sys.argv[1] if len(sys.argv) > 1 else "")
        print(f'{device["udid"]}\t{device["state"]}\t{device["name"]}')
    except (ValueError, KeyError) as error:
        print(error, file=sys.stderr)
        sys.exit(1)
