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

    def test_sensitivity_changes_are_distinct_from_record_changes(self):
        result = io.StringIO()
        record = {"content": "private-content"}
        change = {
            "type": "cloudflare_dns_record",
            "address": "module.example.cloudflare_dns_record.example",
            "change": {"actions": ["update"], "before": record, "after": record,
                       "before_sensitive": {}, "after_sensitive": {"content": True}},
        }
        with contextlib.redirect_stdout(result):
            summarize({"resource_changes": [change]}, "revision")
        self.assertIn("sensitivity labels only update 1", result.getvalue())
        self.assertNotIn("private-content", result.getvalue())

    def test_dns_updates_disclose_only_known_field_names(self):
        fields = runpy.run_path("scripts/plan-summary.py")["dns_fields"]
        change = {
            "before": {"content": "old-value", "comment": "", "private-field": 1},
            "after": {"content": "new-value", "comment": None, "private-field": 2},
            "after_unknown": {"modified_on": True},
        }
        self.assertEqual("comment, content", fields(change))
        change["after"] = dict(change["before"], modified_on="timestamp")
        self.assertEqual("provider metadata", fields(change))
