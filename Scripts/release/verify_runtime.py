#!/usr/bin/env python3
"""Exercise the relocated WebKit in an isolated app, without browser profile access."""

from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import os
from pathlib import Path
import plistlib
import subprocess
import sys
import tempfile
import threading


class Page(BaseHTTPRequestHandler):
    def do_GET(self):
        body = b"<!doctype html><title>ComfyPortal runtime check</title><p>Bundled WebKit</p>"
        self.send_response(200)
        self.send_header("Content-Type", "text/html")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def log_message(self, *args):
        pass


def main():
    source = Path(sys.argv[1]).resolve()
    identity = sys.argv[2]
    with tempfile.TemporaryDirectory(prefix="comfy-webkit-check-") as temp:
        folder = Path(temp)
        app = folder / "RuntimeCheck.app"
        contents = app / "Contents"
        (contents / "MacOS").mkdir(parents=True)
        subprocess.run(["ditto", str(source / "Contents/Frameworks"), str(contents / "Frameworks")], check=True)
        (contents / "Info.plist").write_bytes(plistlib.dumps({
            "CFBundleIdentifier": "com.aryanrogye.ComfyPortal.RuntimeCheck",
            "CFBundleExecutable": "RuntimeCheck", "CFBundlePackageType": "APPL",
            "CFBundleName": "ComfyPortal Runtime Check", "LSUIElement": True,
            "NSAppTransportSecurity": {"NSAllowsLocalNetworking": True},
        }))
        executable = contents / "MacOS/RuntimeCheck"
        subprocess.run(["xcrun", "clang", "-fobjc-arc", "-fblocks", "-arch", "arm64",
                        str(Path(__file__).with_name("runtime_check.m")), "-framework", "AppKit",
                        "-framework", "WebKit", "-o", str(executable)], check=True)
        subprocess.run(["install_name_tool", "-change",
                        "/System/Library/Frameworks/WebKit.framework/Versions/A/WebKit",
                        "@loader_path/../Frameworks/WebKit.framework/Versions/A/WebKit",
                        str(executable)], check=True)
        signed_entitlements = subprocess.run(
            ["codesign", "-d", "--entitlements", "-", "--xml", str(source)],
            capture_output=True, check=True).stdout
        entitlements = folder / "app-entitlements.plist"
        entitlements.write_bytes(plistlib.dumps(plistlib.loads(signed_entitlements) if signed_entitlements else {}))
        subprocess.run(["codesign", "--force", "--sign", identity, "--timestamp",
                        "--options", "runtime", "--entitlements", str(entitlements),
                        "--generate-entitlement-der", str(app)], check=True)
        server = ThreadingHTTPServer(("127.0.0.1", 0), Page)
        thread = threading.Thread(target=server.serve_forever, daemon=True)
        thread.start()
        env = {k: v for k, v in os.environ.items()
               if not k.startswith(("DYLD_", "__XPC_DYLD_", "WEBKIT_"))}
        try:
            subprocess.run([str(executable), f"http://127.0.0.1:{server.server_port}/"],
                           env=env, check=True, timeout=55)
        finally:
            server.shutdown()
            server.server_close()


if __name__ == "__main__":
    main()
