"""Collect each numbered launcher's quota for CodexBar's Antigravity card."""
from concurrent.futures import ThreadPoolExecutor
import json
from pathlib import Path
import subprocess
import sys


def quota_groups(launcher):
    try:
        result = subprocess.run(
            [launcher, "usage", "--json"], stdin=subprocess.DEVNULL,
            stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, check=True, timeout=60,
        )
        report = json.loads(result.stdout)
        if report["status"] != "SUCCESS" or report["command"]["name"] != "usage":
            return []
        groups = []
        for group in report["command"]["data"]["groups"]:
            # CodexBar replaces any group name containing Claude or GPT with "Claude/GPT".
            name = {"Gemini Models": "Gemini", "Claude and GPT models": "C/G"}.get(group["name"], group["name"])
            buckets = []
            for bucket in group["buckets"]:
                buckets.append({**bucket, "id": launcher.name + "-" + bucket["id"]})
            groups.append({"name": f"{launcher.name} {name}", "buckets": buckets})
        return groups
    except (OSError, subprocess.SubprocessError, ValueError, KeyError, TypeError):
        return []


def main():
    shims = Path.home() / ".local/shims"
    launchers = sorted(shims.glob("agy[1-9]"))
    groups = []
    with ThreadPoolExecutor() as pool:
        for launcher, quotas in zip(launchers, pool.map(quota_groups, launchers)):
            if quotas:
                groups.extend(quotas)
            else:
                groups.append({"name": launcher.name, "buckets": [
                    {"id": launcher.name + "-unavailable", "name": "quota", "disabled": True}
                ]})
    if not any(not b.get("disabled") and b.get("remaining_fraction") is not None
               for group in groups for b in group["buckets"]):
        sys.exit(1)
    json.dump({"groups": groups}, sys.stdout)


if __name__ == "__main__":
    main()
