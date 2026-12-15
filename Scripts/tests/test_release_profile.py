import hashlib
import plistlib
import unittest
from datetime import datetime
from pathlib import Path
from unittest.mock import patch

from Scripts.release.package_release import PASSKEY, developer_id_profile


class ReleaseProfileTests(unittest.TestCase):
    @patch("Scripts.release.package_release.subprocess.run")
    def test_requires_matching_distribution_profile(self, decode):
        path = Path("test.provisionprofile")
        key = hashlib.sha1(b"certificate").hexdigest()
        profile = {
            "Name": "Test", "ProvisionsAllDevices": True,
            "ExpirationDate": datetime(2099, 1, 1),
            "ApplicationIdentifierPrefix": ["TEAM"], "TeamIdentifier": ["TEAM"],
            "DeveloperCertificates": [b"certificate"],
            "Entitlements": {"com.apple.application-identifier": "TEAM.app", PASSKEY: True},
        }
        decode.return_value.returncode = 0
        decode.return_value.stdout = plistlib.dumps(profile)
        self.assertEqual(developer_id_profile("app", key, path), (path, "TEAM.app", "TEAM"))
        for change in [{"ProvisionsAllDevices": False}, {"ExpirationDate": datetime(2020, 1, 1)},
                       {"DeveloperCertificates": [b"other"]}, {"Entitlements": {}}]:
            with self.subTest(change=change), self.assertRaises(RuntimeError):
                decode.return_value.stdout = plistlib.dumps({**profile, **change})
                developer_id_profile("app", key, path)
