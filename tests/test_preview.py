import json
import os
import runpy
import subprocess
import unittest

summary = runpy.run_path("scripts/plan-summary.py")
preview = summary["preview"]
action_digest = summary["action_digest"]


def change(name="root", action="update", value="fixture"):
    return {
        "address": f'module.dns_web.cloudflare_dns_record.web["{name}"]',
        "type": "cloudflare_dns_record",
        "change": {
            "actions": [action],
            "before": {"content": "original"},
            "after": {"content": value},
        },
    }


def event(run, *changes):
    return {"type": "test_plan", "@testrun": run, "test_plan": {"resource_changes": changes}}


class PreviewTest(unittest.TestCase):
    def test_only_identical_baseline_noise_is_removed(self):
        existing = change(name="unchanged")
        result = preview([
            event("baseline", existing, change()),
            event("proposed", existing, change(value="edited"), change("new", "create")),
        ])
        self.assertEqual(result["resource_changes"], [change(value="edited"), change("new", "create")])

    def test_incomplete_comparison_fails(self):
        with self.assertRaises(KeyError):
            preview([event("baseline")])

    def test_compare_actions_by_instance_and_ignore_order_and_values(self):
        def fingerprint(*changes):
            return action_digest({"resource_changes": changes})

        expected = fingerprint(change(), change("other", "create"))
        self.assertEqual(expected, fingerprint(change("other", "create"), change(value="live")))
        self.assertNotEqual(expected, fingerprint(change("elsewhere"), change("other", "create")))
        self.assertNotEqual(expected, fingerprint(change(), change("other", "delete")))
        self.assertEqual(fingerprint(), fingerprint(change(action="no-op")))

    def test_push_requires_matching_actions_and_manual_recovery_requires_matching_digest(self):
        plan = {"resource_changes": [change()]}
        expected = action_digest(plan)

        def check(event_name, actions="", reviewed=""):
            return subprocess.run(
                ["python3", "scripts/plan-summary.py"],
                input=json.dumps(plan), text=True, capture_output=True,
                env={**os.environ, "GITHUB_EVENT_NAME": event_name, "GITHUB_SHA": "revision",
                     "PREVIEW_ACTIONS": actions, "REVIEWED_DIGEST": reviewed},
            )

        self.assertEqual(check("push", expected).returncode, 0)
        self.assertNotEqual(check("push").returncode, 0)
        self.assertNotEqual(check("push", "mismatch").returncode, 0)
        recovery = check("workflow_dispatch")
        self.assertEqual(recovery.returncode, 0)
        self.assertNotIn("fixture", recovery.stdout)
        digest = recovery.stdout.split()[-1]
        self.assertEqual(check("workflow_dispatch", reviewed=digest).returncode, 0)
        self.assertNotEqual(check("workflow_dispatch", reviewed="wrong").returncode, 0)
