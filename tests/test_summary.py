import contextlib
import io
import runpy
import unittest

summarize = runpy.run_path("scripts/plan-summary.py")["summarize"]


def summary(action, value, revision="revision"):
    change = {
        "address": 'module.private.cloudflare_dns_record.web["private-name"]',
        "type": "cloudflare_dns_record",
        "change": {"actions": action, "after": {"content": value}},
    }
    result = io.StringIO()
    with contextlib.redirect_stdout(result):
        digest = summarize({"resource_changes": [change]}, revision)
    return digest, result.getvalue()


class PlanTest(unittest.TestCase):
    def test_no_config_disclosure(self):
        digest, output = summary(["delete", "create"], "private-content")
        self.assertNotIn("private", output)
        self.assertIn("cloudflare_dns_record replace 1", output)
        self.assertEqual(64, len(digest))
        self.assertNotEqual(digest, summary(["delete", "create"], "changed")[0])
        self.assertNotEqual(digest, summary(["delete", "create"], "private-content", "other")[0])

    def test_unknown_action_rejected(self):
        with self.assertRaises(ValueError):
            summary(["unrecognized"], "private")
