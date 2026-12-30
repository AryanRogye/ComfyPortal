import hashlib
import plistlib
import unittest
from tempfile import TemporaryDirectory
from datetime import datetime
from pathlib import Path
from unittest.mock import patch

from Scripts.release.package_release import PASSKEY, Runtime, developer_id_profile, fill_keychain_group


class ReleaseProfileTests(unittest.TestCase):
    def test_fills_keychain_group_from_built_app(self):
        entitlements = {"keychain-access-groups": ["$(KEYCHAIN_ACCESS_GROUP)"]}
        fill_keychain_group(entitlements, {"KeychainAccessGroup": "TEAM.passwords"})
        self.assertEqual(entitlements["keychain-access-groups"], ["TEAM.passwords"])
        for info in [{}, {"KeychainAccessGroup": ".passwords"},
                     {"KeychainAccessGroup": "$(KEYCHAIN_ACCESS_GROUP)"}]:
            with self.subTest(info=info), self.assertRaises(RuntimeError):
                fill_keychain_group(entitlements, info)

    def test_rejects_startup_link_to_system_authentication_services(self):
        with TemporaryDirectory() as folder:
            app = Path(folder) / "ComfyPortal.app"
            executable = app / "Contents/MacOS/ComfyPortal"
            dependency = "/System/Library/Frameworks/AuthenticationServices.framework/Versions/A/AuthenticationServices"
            runtime = Runtime(Path(folder), app)
            with patch("Scripts.release.package_release.binaries", return_value=[executable]), \
                 patch("Scripts.release.package_release.dylib_id", return_value=None), \
                 patch("Scripts.release.package_release.dependencies", return_value=[dependency]):
                with self.assertRaisesRegex(RuntimeError, "AuthenticationServices"):
                    runtime.verify()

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
