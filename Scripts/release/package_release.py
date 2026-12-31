#!/usr/bin/env python3
"""Build, relocate, sign, and verify ComfyPortal with its own WebKit runtime."""

import argparse
from datetime import datetime
import hashlib
import os
from pathlib import Path
import plistlib
import re
import shutil
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[2]
MACH_MAGICS = {
    b"\xfe\xed\xfa\xce", b"\xce\xfa\xed\xfe", b"\xfe\xed\xfa\xcf",
    b"\xcf\xfa\xed\xfe", b"\xca\xfe\xba\xbe", b"\xbe\xba\xfe\xca",
    b"\xca\xfe\xba\xbf", b"\xbf\xba\xfe\xca",
}


def run(*args, capture=False, **kwargs):
    kwargs.setdefault("stdout", subprocess.PIPE if capture else None)
    result = subprocess.run([str(a) for a in args], check=True,
                            text=True, **kwargs)
    return result.stdout if capture else None


def log(message):
    print(message, flush=True)


def macho(path):
    if path.is_symlink() or not path.is_file():
        return False
    with path.open("rb") as stream:
        return stream.read(4) in MACH_MAGICS


def binaries(root):
    return sorted(p for p in root.rglob("*") if macho(p))


def dependencies(binary):
    return [line.strip().split(" (compatibility version", 1)[0]
            for line in run("otool", "-L", binary, capture=True).splitlines()[1:]
            if " (compatibility version" in line]


def dylib_id(binary):
    lines = run("otool", "-D", binary, capture=True).splitlines()
    return lines[1].strip() if len(lines) > 1 else None


class Runtime:
    def __init__(self, products, app):
        self.products = products.resolve()
        self.app = app
        self.frameworks = app / "Contents/Frameworks"
        self.frameworks.mkdir(parents=True, exist_ok=True)
        self.sources = {}  # Resolved original file -> relocated file.
        self.processed = set()

    def copy(self, source, target):
        """Preserve internal framework links; materialize links outside a bundle."""
        source = source.absolute()
        source_root = source.resolve()
        if source_root != self.products and self.products not in source_root.parents:
            raise RuntimeError(f"WebKit link escapes the products directory: {source}")

        def visit(src, dst):
            # Xcode emits optional framework directory aliases even when that
            # directory was never populated (for example WebCore/Frameworks).
            if src.is_symlink() and not src.exists() and src.name in {"Frameworks", "Helpers", "XPCServices"}:
                return
            real = src.resolve(strict=True)
            if real != self.products and self.products not in real.parents:
                raise RuntimeError(f"WebKit link escapes the products directory: {src}")
            if src.is_symlink() and (real == source_root or source_root in real.parents):
                dst.symlink_to(os.readlink(src))
                return
            if real.is_dir():
                dst.mkdir(parents=True, exist_ok=True)
                for child in real.iterdir():
                    if child.name in {"_CodeSignature", "Headers", "PrivateHeaders", "Modules"}:
                        continue
                    visit(child, dst / child.name)
            else:
                dst.parent.mkdir(parents=True, exist_ok=True)
                shutil.copy2(real, dst)
                dst.chmod(dst.stat().st_mode | 0o200)
                self.sources.setdefault(real, dst)

        visit(source, target)

    def ensure_framework(self, name):
        target = self.frameworks / name
        if not target.exists():
            log(f"  Embed {name}")
            self.copy(self.products / name, target)
        return target

    def local_dependency(self, name):
        # Use the innermost framework (WebCore is nested under system WebKit).
        parts = name.split("/")
        indices = [i for i, part in enumerate(parts) if part.endswith(".framework")]
        if indices:
            index = indices[-1]
            original = self.products.joinpath(*parts[index:])
            if original.exists():
                self.ensure_framework(parts[index])
                return self.sources[original.resolve()]
        original = self.products / parts[-1]
        if original.is_file() and original.suffix == ".dylib":
            real = original.resolve()
            if real not in self.sources:
                log(f"  Embed {original.name}")
                self.copy(original, self.frameworks / original.name)
            return self.sources[real]
        if str(self.products) in name:
            raise RuntimeError(f"Unresolved build-directory dependency: {name}")
        return None

    def relocate(self):
        self.ensure_framework("WebKit.framework")
        while True:
            pending = [p for p in binaries(self.app) if p not in self.processed]
            if not pending:
                break
            for binary in pending:
                original_id = dylib_id(binary)
                changes = []
                for dep in dependencies(binary):
                    if dep == original_id:
                        continue
                    destination = self.local_dependency(dep)
                    if destination:
                        relative = os.path.relpath(destination, binary.parent)
                        changes.extend(["-change", dep, "@loader_path/" + relative])
                if original_id and self.frameworks in binary.parents:
                    changes.extend(["-id", "@rpath/" + str(binary.relative_to(self.frameworks))])
                # Remove development rpaths; all bundled edges now use loader-relative paths.
                commands = run("otool", "-l", binary, capture=True)
                rpaths = re.findall(r"cmd LC_RPATH\n.*?\n\s*path (.*?) \(offset", commands)
                for rpath in set(rpaths):
                    if rpath.startswith("/") and not rpath.startswith(("/usr/lib", "/System/Library")):
                        changes.extend(["-delete_rpath", rpath])
                if changes:
                    run("install_name_tool", *changes, binary)
                self.processed.add(binary)

        # These headers are build-time only. Check the packaged runtime for dangling
        # links and any accidental links back to the checkout before signing it.
        for path in self.app.rglob("*"):
            if path.is_symlink():
                real = path.resolve(strict=True)
                if self.app not in real.parents:
                    raise RuntimeError(f"Packaged symlink escapes app: {path}")

    def verify(self):
        count = 0
        for binary in binaries(self.app):
            own_id = dylib_id(binary)
            for dep in dependencies(binary):
                if binary.parent == self.app / "Contents/MacOS" and "/AuthenticationServices.framework/" in dep:
                    raise RuntimeError("Linking AuthenticationServices at startup loads system WebKit helpers")
                if dep == own_id:
                    continue
                if dep.startswith("@loader_path/"):
                    target = (binary.parent / dep.removeprefix("@loader_path/")).resolve()
                    if not target.is_file() or self.app not in target.parents:
                        raise RuntimeError(f"Broken dependency: {binary}: {dep}")
                    count += 1
                elif self.local_dependency(dep):
                    raise RuntimeError(f"Still references unbundled WebKit: {binary}: {dep}")
                elif dep.startswith("/") and not dep.startswith(("/usr/lib/", "/System/Library/")):
                    raise RuntimeError(f"Non-system absolute dependency: {binary}: {dep}")
        log(f"Verified {count} bundled dependency references; no checkout paths.")


def identity(requested):
    text = run("security", "find-identity", "-v", "-p", "codesigning", capture=True)
    found = re.findall(r'\) ([0-9A-F]{40}) "([^"]+)"', text)
    if requested:
        matches = [(key, name) for key, name in found if requested in (key, name)]
    else:
        matches = [(key, name) for key, name in found if name.startswith("Developer ID Application:")]
    if len(matches) != 1:
        raise RuntimeError("Select one valid Developer ID Application identity with --identity.\n" + text)
    return matches[0]


PASSKEY = "com.apple.developer.web-browser.public-key-credential"


def developer_id_profile(bundle_id, identity_key, supplied):
    """Find an unexpired distribution profile for this app and signing certificate."""
    library = Path.home() / "Library"
    folders = [library / "Developer/Xcode/UserData/Provisioning Profiles",
               library / "MobileDevice/Provisioning Profiles"]
    candidates = [supplied] if supplied else [
        path for folder in folders for path in folder.glob("*.provisionprofile")
    ]
    for path in candidates:
        result = subprocess.run(["security", "cms", "-D", "-i", str(path)], capture_output=True)
        if result.returncode:
            if supplied:
                raise RuntimeError(f"Cannot decode provisioning profile: {path}")
            continue
        profile = plistlib.loads(result.stdout)
        allowed = profile["Entitlements"]
        if not profile.get("ProvisionsAllDevices") or not allowed.get(PASSKEY):
            continue
        if profile["ExpirationDate"] <= datetime.utcnow():
            continue
        app_id = profile["ApplicationIdentifierPrefix"][0] + "." + bundle_id
        if allowed.get("com.apple.application-identifier") != app_id:
            continue
        if any(hashlib.sha1(cert).hexdigest().upper() == identity_key.upper()
               for cert in profile["DeveloperCertificates"]):
            log(f"Using Developer ID profile: {profile['Name']}")
            return path, app_id, profile["TeamIdentifier"][0]
    raise RuntimeError(f"Passkeys require a valid Developer ID profile for {bundle_id} "
                       f"authorizing {PASSKEY} and the selected certificate. "
                       "Pass --provisioning-profile PATH or install it in Xcode.")


def fill_keychain_group(entitlements, info):
    """Replace $(KEYCHAIN_ACCESS_GROUP) with the value Xcode put in the app's Info.plist.

    Only Xcode fills in build settings, and this script signs from the source entitlements file.
    """
    group = info.get("KeychainAccessGroup", "")
    if not group or group.startswith(".") or "$(" in group:
        raise RuntimeError(f"App has no usable KeychainAccessGroup in Info.plist: {group!r}")
    entitlements["keychain-access-groups"] = [group]


def sign(app, signing_identity, scratch, app_entitlements):
    app_entitlements.pop("com.apple.security.get-task-allow", None)
    # This managed entitlement needs an Apple-authorized distribution profile.
    # macOS HTTP/HTTPS handlers are declared in Info.plist; do not carry the
    # development-profile entitlement into this standalone Developer ID app.
    if app_entitlements.pop("com.apple.developer.web-browser", None):
        log("  Omit profile-restricted web-browser entitlement from the standalone macOS signature")
    app_entitlements_path = scratch / "app-entitlements.plist"
    app_entitlements_path.write_bytes(plistlib.dumps(app_entitlements))
    # Re-sign inside out, with entitlements on executables only, never --deep.
    code = binaries(app)
    containers = [p for p in app.rglob("*")
                  if p.is_dir() and not p.is_symlink() and p.suffix in {".xpc", ".framework", ".app", ".appex", ".bundle"}
                  and (p.suffix == ".framework" or (p / "Contents/Info.plist").exists())]
    bundle_executables = set()
    for bundle in containers + [app]:
        info_path = bundle / ("Resources/Info.plist" if bundle.suffix == ".framework" else "Contents/Info.plist")
        if info_path.exists():
            info = plistlib.loads(info_path.read_bytes())
            executable = info.get("CFBundleExecutable")
            if executable:
                candidate = bundle / (executable if bundle.suffix == ".framework" else "Contents/MacOS/" + executable)
                bundle_executables.add(candidate.resolve())

    for item in sorted(code + containers + [app], key=lambda p: len(p.parts), reverse=True):
        if item in code and item.resolve() in bundle_executables:
            continue
        options = ["codesign", "--force", "--sign", signing_identity, "--timestamp", "--options", "runtime"]
        if item == app:
            options.extend(["--entitlements", str(app_entitlements_path), "--generate-entitlement-der"])
        elif item.suffix == ".xpc":
            # Local WebKit builds have development signatures. Keep operational
            # entitlements, remove debugger access, and provide JIT for WebContent.
            result = subprocess.run(["codesign", "-d", "--entitlements", "-", "--xml", str(item)],
                                    capture_output=True, check=True)
            entitlements = plistlib.loads(result.stdout) if result.stdout else {}
            entitlements.pop("com.apple.security.get-task-allow", None)
            entitlements.pop("com.apple.security.cs.disable-library-validation", None)
            if "WebContent" in item.name:
                entitlements["com.apple.security.cs.allow-jit"] = True
            path = scratch / (item.name + ".plist")
            path.write_bytes(plistlib.dumps(entitlements))
            options.extend(["--entitlements", str(path), "--generate-entitlement-der"])
        run(*options, item)
    run("codesign", "--verify", "--deep", "--strict", "--verbose=2", app)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--provisioning-profile", type=Path, help="Developer ID profile for passkeys")
    parser.add_argument("--app", type=Path, help="Package an existing Release .app instead of building")
    parser.add_argument("--output", type=Path, default=ROOT / "build/release/ComfyPortal.app")
    parser.add_argument("--webkit-products", type=Path, default=ROOT / "references/WebKit/WebKitBuild/cmake-mac/Release")
    parser.add_argument("--identity", default=os.environ.get("SIGN_IDENTITY"), help="Developer ID Application certificate name or SHA-1")
    args = parser.parse_args()
    key, name = identity(args.identity)
    products = args.webkit_products.resolve(strict=True)
    if not (products / "WebKit.framework/WebKit").is_file():
        raise RuntimeError(f"No built WebKit framework in {products}")
    output = args.output.absolute()
    if output.suffix != ".app":
        raise RuntimeError("--output must end in .app")
    if output == Path("/Applications/ComfyPortal.app") or output == args.app:
        raise RuntimeError("Use a separate output path; never package over the source or installed app")
    output.parent.mkdir(parents=True, exist_ok=True)
    log(f"Signing identity: {name}")
    source = args.app
    if source is None:
        log("Building Release (no archive). Full log: build/release-build.log")
        log_path = ROOT / "build/release-build.log"
        log_path.parent.mkdir(exist_ok=True)
        with log_path.open("w") as build_log:
            try:
                run("xcodebuild", "-project", ROOT / "ComfyPortal.xcodeproj", "-scheme", "MacOSRelease",
                    "-configuration", "Release", "-destination", "platform=macOS,arch=arm64",
                    "-derivedDataPath", ROOT / "build/release-derived-data", "build",
                    "CODE_SIGNING_ALLOWED=NO", "ARCHS=arm64", "ONLY_ACTIVE_ARCH=YES",
                    f"CUSTOM_WEBKIT_PRODUCTS={products}", stdout=build_log, stderr=subprocess.STDOUT)
            except subprocess.CalledProcessError:
                print("\n".join(log_path.read_text().splitlines()[-70:]), file=sys.stderr)
                raise
        source = ROOT / "build/release-derived-data/Build/Products/Release/ComfyPortal.app"
    source = source.resolve(strict=True)
    if source == output.resolve():
        raise RuntimeError("Source and output must differ")
    entitlements = plistlib.loads((ROOT / "ComfyPortalMacOS/ComfyPortalMacOS.entitlements").read_bytes())
    info = plistlib.loads((source / "Contents/Info.plist").read_bytes())
    fill_keychain_group(entitlements, info)
    profile = None
    if entitlements.get(PASSKEY):
        profile, app_id, team = developer_id_profile(info["CFBundleIdentifier"], key, args.provisioning_profile)
        entitlements["com.apple.application-identifier"] = app_id
        entitlements["com.apple.developer.team-identifier"] = team
    with tempfile.TemporaryDirectory(prefix=".comfy-release-", dir=output.parent) as temp:
        scratch = Path(temp)
        app = scratch / "ComfyPortal.app"
        run("ditto", source, app)
        # A Developer ID signature does not use an Apple Development profile.
        (app / "Contents/embedded.provisionprofile").unlink(missing_ok=True)
        if profile:
            shutil.copyfile(profile, app / "Contents/embedded.provisionprofile")
        shutil.rmtree(app / "Contents/_CodeSignature", ignore_errors=True)
        runtime = Runtime(products, app)
        log("Embedding and relocating the custom WebKit runtime…")
        runtime.relocate()
        runtime.verify()
        log("Signing nested code and app…")
        sign(app, key, scratch, entitlements)
        log("Testing bundled WebKit and its WebContent process without DYLD overrides…")
        run(sys.executable, ROOT / "Scripts/release/verify_runtime.py", app, key)
        if output.exists():
            backup = output.with_name(output.name + ".previous")
            if backup.exists():
                shutil.rmtree(backup)
            output.rename(backup)
            app.rename(output)
            shutil.rmtree(backup)
        else:
            app.rename(output)
    log(f"\nSigned app: {output}")
    run("du", "-sh", output)
    log("Developer ID signed; notarization is a separate step before public distribution.")


if __name__ == "__main__":
    try:
        main()
    except (RuntimeError, subprocess.CalledProcessError, OSError) as error:
        sys.exit(f"Release failed: {error}")
