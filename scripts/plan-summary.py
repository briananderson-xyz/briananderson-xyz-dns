"""Summarize a Terraform JSON plan without emitting IDs, keys or values."""
import collections
import hashlib
import json
import os
import re
import sys


# Never use arbitrary provider keys in public output. Values and resource
# addresses stay private even when they are not marked sensitive by Terraform.
DNS_FIELDS = {
    "name", "zone_id", "type", "content", "data", "ttl", "priority",
    "proxied", "settings", "tags", "comment", "private_routing",
}


def dns_fields(change):
    before, after = change["before"], change["after"]
    unknown = change.get("after_unknown") or {}
    changed = [key for key in sorted(DNS_FIELDS)
               if before.get(key) != after.get(key) or unknown.get(key) is True]
    return ", ".join(changed) if changed else "provider metadata"


def summarize(plan, revision):
    changes = collections.Counter()
    fingerprint = hashlib.sha256(revision.encode())
    for resource in sorted(plan.get("resource_changes", []), key=lambda r: r["address"]):
        change = resource["change"]
        actions = change["actions"]
        if actions == ["no-op"]:
            continue
        if actions not in (["create"], ["update"], ["delete"], ["read"],
                           ["delete", "create"], ["create", "delete"], ["forget"]):
            raise ValueError("Unsupported change")
        kind = resource["type"]
        if not re.fullmatch(r"(cloudflare|random)_[a-z0-9_]+", kind):
            raise ValueError("Unsupported resource")
        action = "replace" if len(actions) > 1 else actions[0]
        # Only these predeclared labels can appear in the public summary.
        labels = {
            'module.dns_web.cloudflare_dns_record.web["home"]': "obsolete alias",
            'module.dns_verification.cloudflare_dns_record.verification["dmarc-cloudflare"]': "duplicate mail policy",
            'module.dns_mail.cloudflare_dns_record.dmarc["dmarc"]': "primary mail policy",
            'module.api_worker.cloudflare_workers_script.api_proxy': "production API",
            'module.api_worker_dev.cloudflare_workers_script.api_proxy': "dev API",
            'module.mcp_gateway.cloudflare_workers_script.mcp_gateway': "gateway",
        }
        label = labels.get(resource["address"], kind)
        if (actions == ["update"] and change.get("before") == change.get("after")
                and change.get("before_sensitive") != change.get("after_sensitive")):
            label = "sensitivity labels only"
        elif resource["address"].startswith("module.dns_tunnel.cloudflare_zero_trust_access_policy.service_token["):
            label = "service token policy"
        elif kind == "cloudflare_dns_record" and actions == ["update"]:
            label += " (" + dns_fields(change) + ")"
        changes[label, action] += 1
        # Compare revision, addresses and proposed values without serializing
        # provider timestamps or the plan's run-specific metadata.
        signature = [resource["address"], actions, change.get("before"),
                     change.get("after"), change.get("after_unknown")]
        fingerprint.update(json.dumps(signature, sort_keys=True).encode())
    print("Terraform changes by resource type")
    for (kind, action), count in sorted(changes.items()):
        print(f"{kind} {action} {count}")
    if not changes:
        print("No resource changes")
    return fingerprint.hexdigest()


def preview(events):
    plans = {event["@testrun"]: event["test_plan"]["resource_changes"]
             for event in events if event["type"] == "test_plan"}
    # Mock providers can generate computed Worker fields that Terraform
    # subsequently wants to unset. Only subtract identical baseline changes.
    baseline = {r["address"]: r["change"] for r in plans["baseline"]}
    return {"resource_changes": [
        r for r in plans["proposed"] if r["change"] != baseline.get(r["address"])
    ]}


def action_digest(plan):
    # Compare exact instance addresses privately, including replacement order.
    actions = sorted((r["address"], r["change"]["actions"])
                     for r in plan["resource_changes"]
                     if r["change"]["actions"] != ["no-op"])
    return hashlib.sha256(json.dumps(actions).encode()).hexdigest()


if __name__ == "__main__":
    if sys.argv[1:] == ["--preview"]:
        plan = preview(map(json.loads, sys.stdin))
        summarize(plan, "preview")
        if os.getenv("GITHUB_OUTPUT"):
            with open(os.environ["GITHUB_OUTPUT"], "a") as output:
                print(f"actions={action_digest(plan)}", file=output)
    else:
        plan = json.load(sys.stdin)
        digest = summarize(plan, os.environ["GITHUB_SHA"])
        print(f"Plan digest {digest}")
        if os.environ["GITHUB_EVENT_NAME"] == "push":
            if action_digest(plan) != os.environ["PREVIEW_ACTIONS"]:
                sys.exit("Live actions differ from the PR preview. Review the main plan before manual recovery.")
        elif os.getenv("REVIEWED_DIGEST") and digest != os.environ["REVIEWED_DIGEST"]:
            sys.exit("The reviewed plan changed. Review a new plan before applying.")
