"""Check the Cloudflare response transform phase without logging API data."""
import http.client
import json
import os
import re
import sys

PHASE = "http_response_headers_transform"
RESOURCE = "module.zone_settings.cloudflare_ruleset.site_headers"
ZONE = "cloudflare_zone.domain"


def check_phase(zone, token):
    if not re.fullmatch("[a-fA-F0-9]{32}", zone) or not token:
        return "Invalid Cloudflare configuration."
    client = http.client.HTTPSConnection("api.cloudflare.com", timeout=15)
    try:
        client.request("GET", f"/client/v4/zones/{zone}/rulesets/phases/{PHASE}/entrypoint",
                       headers={"Authorization": "Bearer " + token})
        response = client.getresponse()
        if response.status == 404:
            return None
        if response.status == 200:
            return "Response transform phase exists outside state. Reconcile its rules before import."
        if response.status in (401, 403):
            return "Cloudflare denied access to response transforms. Check Zone Transform Rules permissions."
        return "Cloudflare could not confirm the response transform phase is absent."
    except (OSError, ValueError, http.client.HTTPException):
        return "Cloudflare response transform phase check failed."
    finally:
        client.close()


def apply_error(output):
    # Terraform diagnostics include private URLs and identifiers. Only emit fixed strings.
    if ZONE in output and re.search(r"\b(401|403)\b|authentication error|not authorized|permission", output, re.I):
        return "Cloudflare refused to add a domain. The token needs Zone Edit on all zones in the account."
    if RESOURCE not in output:
        return "Terraform apply failed."
    if re.search(r"\b(401|403)\b|authentication error|not authorized|permission denied", output, re.I):
        return "Cloudflare denied the response transform. Check Zone Transform Rules Write."
    if re.search(r"already exists|duplicate|\b409\b", output, re.I):
        return "Cloudflare reported an existing response transform. Check the phase before retrying."
    if re.search(r"\b(400|422)\b|invalid (expression|value|header)", output, re.I):
        return "Cloudflare rejected the response transform configuration."
    return "Response transform deployment failed."


if __name__ == "__main__":
    if sys.argv[1:] == ["apply-error"]:
        print("::error::" + apply_error(sys.stdin.read()))
    elif sys.argv[1:] == ["preflight"]:
        resources = json.load(sys.stdin).get("resource_changes", [])
        if any(r["address"] == RESOURCE and "create" in r["change"]["actions"] for r in resources):
            error = check_phase(os.environ["TF_VAR_cloudflare_zone_id"],
                                os.environ["TF_VAR_cloudflare_api_token"])
            if error:
                sys.exit("::error::" + error)
            print("Cloudflare response transform phase is available for creation.")
    else:
        sys.exit("Expected preflight or apply-error.")
