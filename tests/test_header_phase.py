import runpy
import unittest
from unittest.mock import patch

module = runpy.run_path("scripts/check-header-phase.py")


class HeaderPhaseTest(unittest.TestCase):
    @patch("http.client.HTTPSConnection")
    def test_only_missing_phase_allows_create(self, connection):
        client = connection.return_value
        for status, reason in [(404, None), (200, "exists"), (403, "denied"), (500, "confirm")]:
            client.getresponse.return_value.status = status
            error = module["check_phase"]("0" * 32, "test-only")
            if reason is None:
                self.assertIsNone(error)
            else:
                self.assertIn(reason, error)
            self.assertEqual("GET", client.request.call_args.args[0])
            client.close.assert_called()
        client.request.side_effect = OSError("private diagnostic")
        self.assertNotIn("private", module["check_phase"]("0" * 32, "test-only"))

    def test_error_reports_only_fixed_labels(self):
        for diagnostic, expected in [("403 Forbidden", "denied"), ("400 Bad Request", "rejected"),
                                     ("already exists", "existing"), ("unknown", "failed")]:
            error = module["apply_error"](module["RESOURCE"] + "\nprivate data " + diagnostic)
            self.assertIn(expected, error)
            self.assertNotIn("private", error)
        error = module["apply_error"](module["ZONE"] + "\nprivate data 403 Forbidden")
        self.assertIn("Zone Edit", error)
        self.assertNotIn("private", error)
        self.assertEqual(module["apply_error"]("403 unrelated service"), "Terraform apply failed.")
