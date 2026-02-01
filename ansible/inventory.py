#!/usr/bin/env python3
import json
import os
import re
import subprocess
import sys
from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]
DEFAULT_ENV_DIR = ROOT / "environments" / "dev"
STRICT_HOSTKEY_ARGS = "-o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null"


def load_inventory() -> dict:
    workdir = resolve_tf_workdir()

    data = subprocess.check_output(
        ["terraform", "output", "-json", "ansible_inventory"],
        cwd=workdir,
        text=True,
    )
    payload = json.loads(data)
    if isinstance(payload, dict) and "value" in payload:
        payload = payload["value"]
    inventory = normalize_inventory(payload)

    ssh_access = load_output(workdir, "ssh_access")
    ansible_password = resolve_ansible_password(workdir)
    apply_local_ssh(inventory["_meta"]["hostvars"], ssh_access, ansible_password)
    return inventory


def normalize_inventory(inventory: dict) -> dict:
    if not isinstance(inventory, dict):
        return {"_meta": {"hostvars": {}}, "all": {"hosts": []}}

    hostvars = {}
    existing_meta = inventory.get("_meta")
    if isinstance(existing_meta, dict):
        hostvars.update(existing_meta.get("hostvars", {}) or {})

    def process_group(group: dict) -> None:
        hosts = group.get("hosts")
        if isinstance(hosts, dict):
            for name, vars_map in hosts.items():
                if isinstance(vars_map, dict):
                    merged = hostvars.get(name, {})
                    merged.update(vars_map)
                    hostvars[name] = merged
            group["hosts"] = list(hosts.keys())

    if "all" in inventory and isinstance(inventory["all"], dict):
        process_group(inventory["all"])
        children = inventory["all"].get("children")
        if isinstance(children, dict):
            for child in children.values():
                if isinstance(child, dict):
                    process_group(child)

    all_hosts = sorted(hostvars.keys())
    return {"all": {"hosts": all_hosts}, "_meta": {"hostvars": hostvars}}


def resolve_tf_workdir() -> Path:
    env_dir = os.getenv("TF_ENV_DIR")
    workdir = Path(env_dir).expanduser().resolve() if env_dir else None
    if workdir is None and DEFAULT_ENV_DIR.exists():
        workdir = DEFAULT_ENV_DIR
    if workdir is None:
        workdir = ROOT
    return workdir


def load_output(workdir: Path, name: str):
    try:
        data = subprocess.check_output(
            ["terraform", "output", "-json", name],
            cwd=workdir,
            text=True,
        )
    except subprocess.CalledProcessError:
        return {}
    try:
        return json.loads(data)
    except json.JSONDecodeError:
        return {}


def resolve_ansible_password(workdir: Path) -> str:
    env_password = os.getenv("ANSIBLE_PASSWORD")
    if env_password:
        return env_password

    tfvars = workdir / "terraform.tfvars"
    if not tfvars.exists():
        return ""

    content = tfvars.read_text()
    match = re.search(r'^\s*default_ansible_password\s*=\s*"([^"]+)"', content, re.MULTILINE)
    if match:
        return match.group(1)
    return ""


def apply_local_ssh(hostvars: dict, ssh_access: dict, ansible_password: str) -> None:
    port_map = {}
    for user_name, entry in (ssh_access or {}).items():
        if not isinstance(entry, dict):
            continue
        for role, cmd in entry.items():
            if not isinstance(cmd, str):
                continue
            match = re.search(r"-p\s+([0-9]+)", cmd)
            if not match:
                continue
            port_map[f"{user_name}-{role}"] = int(match.group(1))

    for host, vars_map in hostvars.items():
        if not isinstance(vars_map, dict):
            continue
        if ansible_password:
            vars_map.setdefault("ansible_user", "ansible")
            vars_map.setdefault("ansible_password", ansible_password)

        vm_type = vars_map.get("vm_type")
        if vm_type == "external" and host in port_map:
            vars_map["ansible_host"] = "127.0.0.1"
            vars_map["ansible_port"] = port_map[host]
            vars_map["ansible_ssh_common_args"] = STRICT_HOSTKEY_ARGS
            continue

        if vm_type == "internal":
            user = host.split("-", 1)[0]
            bastion = f"{user}-control"
            bastion_port = port_map.get(bastion)
            if bastion_port:
                proxy = f"-o ProxyJump=ansible@127.0.0.1:{bastion_port} {STRICT_HOSTKEY_ARGS}"
                existing = vars_map.get("ansible_ssh_common_args", "")
                vars_map["ansible_ssh_common_args"] = f"{existing} {proxy}".strip()


def main() -> None:
    inventory = load_inventory()

    if "--host" in sys.argv:
        print(json.dumps({}))
        return

    print(json.dumps(inventory))


if __name__ == "__main__":
    main()
