#!/usr/bin/env python3
import json
import subprocess
import sys
from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]


def load_inventory() -> dict:
    data = subprocess.check_output(
        ["terraform", "output", "-json", "ansible_inventory"],
        cwd=ROOT,
        text=True,
    )
    return json.loads(data)["value"]


def main() -> None:
    inventory = load_inventory()

    if "--host" in sys.argv:
        print(json.dumps({}))
        return

    print(json.dumps(inventory))


if __name__ == "__main__":
    main()
