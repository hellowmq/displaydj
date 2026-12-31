#!/usr/bin/env python3
"""
audit-guidelines.py - Continuous executable audit for DisplayDJ & DisplayDJ Lite.
Enforces UI density, dual-product boundaries, hardware/CoreGraphics safety,
interaction/accessibility invariants, license presence, and doc hygiene.
"""

import os
import re
import subprocess
import sys
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parent.parent

FORBIDDEN_UI_PATTERNS = [
    (r'"调节中"', 'Unnecessary status label "调节中"'),
    (r'"正在确认"', 'Unnecessary interim status "正在确认"'),
    (r'case \.confirmed: "已确认"', 'Unnecessary status label "已确认"'),
    (r'"百分比为上次确认值"', 'Redundant secondary label "百分比为上次确认值"'),
    (r'"内建屏仅调节亮度"', 'Redundant explanatory text "内建屏仅调节亮度"'),
    (r'"其他屏按相同百分点变化"', 'Redundant toggle description "其他屏按相同百分点变化"'),
    (r'Text\("别名留空使用系统名称"\)', 'Duplicate TextField explanation "别名留空使用系统名称"'),
]

SOURCES_DIR = REPO_ROOT / "Sources"
LITE_DIR = SOURCES_DIR / "DisplayDJLite"
FULL_DIR = SOURCES_DIR / "DisplayDJBar"
UI_DIR = SOURCES_DIR / "DisplayDJUI"

FORBIDDEN_LITE_SYMBOLS = [
    ("import VibeDisplayServer", "Lite must not import VibeDisplayServer."),
    ("import DisplayCLI", "Lite must not import DisplayCLI."),
    ("import DisplayDJCLI", "Lite must not import DisplayDJCLI."),
    ("import DisplayDJBar", "Lite must not import DisplayDJBar."),
    ("DISPLAYDJ_HOME", "Lite must use DISPLAYDJ_LITE_HOME, never DISPLAYDJ_HOME."),
    ("LaunchAgent", "Lite must not reference LaunchAgent or background daemons."),
    ("GammaBackend", "Lite must not use Gamma software dimming."),
    ("SoftwareDimming", "Lite must not include software dimming."),
    ("DisplayModeService", "Lite must not include display mode switching."),
    ("DisplayProfileService", "Lite must not include display profiles."),
]

FORBIDDEN_LITE_COPY_PHRASES = [
    ("未启用软件调光", "Lite has no software dimming switch; explain hardware-only scope or guide to DisplayDJ 完整版."),
    ("启用软件调光", "Lite has no software dimming switch; explain hardware-only scope or guide to DisplayDJ 完整版."),
    ("开启软件调光", "Lite has no software dimming switch; explain hardware-only scope or guide to DisplayDJ 完整版."),
    ("软件调暗", "Lite has no software dimming feature; explain hardware-only scope or guide to DisplayDJ 完整版."),
]

FORBIDDEN_PACKAGE_LITE_DEPS = (
    "VibeDisplayServer",
    "DisplayCLI",
    "DisplayDJCLI",
    "DisplayDJBar",
)


def _swift_files(directory: Path):
    if not directory.exists():
        return
    for root, _, files in os.walk(directory):
        for file in sorted(files):
            if file.endswith(".swift"):
                yield Path(root) / file


def _strip_swift_comments(source: str) -> str:
    # Preserve string literals so URLs like "https://..." are not truncated as line comments.
    pattern = re.compile(r'("(?:\\.|[^"\\])*")|/\*.*?\*/|//[^\n]*', flags=re.DOTALL)
    return pattern.sub(lambda m: m.group(1) if m.group(1) is not None else "", source)


def audit_ui_texts() -> list[str]:
    violations = []
    for directory in (LITE_DIR, FULL_DIR, UI_DIR):
        for path in _swift_files(directory):
            rel_path = path.relative_to(REPO_ROOT)
            content = path.read_text(encoding="utf-8")
            for pattern, reason in FORBIDDEN_UI_PATTERNS:
                for m in re.finditer(pattern, content):
                    line_no = content[: m.start()].count("\n") + 1
                    violations.append(f"{rel_path}:{line_no}: {reason}")
    return violations


def audit_package_boundaries() -> list[str]:
    violations = []
    pkg_path = REPO_ROOT / "Package.swift"
    if not pkg_path.exists():
        return ["Package.swift missing."]
    content = pkg_path.read_text(encoding="utf-8")
    m = re.search(
        r'\.executableTarget\(\s*name:\s*"DisplayDJLite"[^)]*dependencies:\s*\[([^\]]*)\]',
        content,
        re.DOTALL,
    )
    if not m:
        return ["Package.swift: could not locate DisplayDJLite target dependencies."]
    deps_block = m.group(1)
    for forbidden in FORBIDDEN_PACKAGE_LITE_DEPS:
        if f'"{forbidden}"' in deps_block:
            violations.append(f"Package.swift: DisplayDJLite must not depend on {forbidden}.")
    return violations


def audit_product_boundaries() -> list[str]:
    violations = []
    if not LITE_DIR.exists():
        return violations

    for path in _swift_files(LITE_DIR):
        rel_path = path.relative_to(REPO_ROOT)
        code = _strip_swift_comments(path.read_text(encoding="utf-8"))
        for token, reason in FORBIDDEN_LITE_SYMBOLS:
            if token in code:
                violations.append(f"{rel_path}: {reason}")
        for literal in re.findall(r'"(?:\\.|[^"\\])*"', code):
            for phrase, reason in FORBIDDEN_LITE_COPY_PHRASES:
                if phrase in literal:
                    violations.append(f"{rel_path}: forbidden Lite copy '{phrase}': {reason}")

    lite_view = LITE_DIR / "LiteView.swift"
    if lite_view.exists():
        content = lite_view.read_text(encoding="utf-8")
        if ".frame(width: 360)" not in content:
            violations.append("Sources/DisplayDJLite/LiteView.swift: Panel width must remain compact 360pt.")

    sys.path.insert(0, str(REPO_ROOT / "scripts"))
    try:
        import product_config
        full = product_config.PRODUCTS["full"]
        lite = product_config.PRODUCTS["lite"]
        if full.bundle_id == lite.bundle_id:
            violations.append("scripts/product_config.py: Full and Lite bundle IDs must remain distinct.")
        full.source_version()
        lite.source_version()
    except Exception as exc:
        violations.append(f"scripts/product_config.py: failed product contract check ({exc}).")
    finally:
        if str(REPO_ROOT / "scripts") in sys.path:
            sys.path.remove(str(REPO_ROOT / "scripts"))

    return violations


def audit_hardware_safety() -> list[str]:
    violations = []
    for path in _swift_files(SOURCES_DIR):
        rel_path = path.relative_to(REPO_ROOT)
        code = _strip_swift_comments(path.read_text(encoding="utf-8"))
        if ".permanently" in code:
            violations.append(f"{rel_path}: CoreGraphics .permanently configuration is forbidden.")
        if re.search(r'"/bin/(?:z?sh)"', code) and '"-c"' in code:
            violations.append(f"{rel_path}: Shell -c invocation is forbidden; pass structured args.")
    return violations


def audit_interaction_contracts() -> list[str]:
    violations = []

    refresh_btn = UI_DIR / "RefreshFeedbackButton.swift"
    if refresh_btn.exists():
        txt = refresh_btn.read_text(encoding="utf-8")
        if '"arrow.clockwise"' not in txt:
            violations.append("Sources/DisplayDJUI/RefreshFeedbackButton.swift: must use arrow.clockwise.")
        if "reduceMotion" not in txt or ".symbolEffect" not in txt:
            violations.append("Sources/DisplayDJUI/RefreshFeedbackButton.swift: rotation must respect reduceMotion.")

    full_controls = FULL_DIR / "DisplayCardControls.swift"
    if full_controls.exists():
        txt = full_controls.read_text(encoding="utf-8")
        if "design: .monospaced" not in txt:
            violations.append("Sources/DisplayDJBar/DisplayCardControls.swift: readout must use monospaced digits.")
        if "reduceMotion" not in txt or ".contentTransition" not in txt:
            violations.append("Sources/DisplayDJBar/DisplayCardControls.swift: numeric transition must respect reduceMotion.")

    lite_controls = LITE_DIR / "LiteBrightnessControls.swift"
    if lite_controls.exists():
        txt = lite_controls.read_text(encoding="utf-8")
        if "design: .monospaced" not in txt:
            violations.append("Sources/DisplayDJLite/LiteBrightnessControls.swift: readout must use monospaced digits.")
        if ".onDisappear" not in txt or "dragging = false" not in txt:
            violations.append("Sources/DisplayDJLite/LiteBrightnessControls.swift: must clear dragging on .onDisappear.")

    lite_confirm = LITE_DIR / "LiteDisconnectConfirmation.swift"
    if lite_confirm.exists():
        txt = lite_confirm.read_text(encoding="utf-8")
        if '.keyEquivalent = "\\r"' not in txt or "53" not in txt:
            violations.append("Sources/DisplayDJLite/LiteDisconnectConfirmation.swift: Cancel must bind Return and monitor Escape (53).")

    return violations


def audit_licenses() -> list[str]:
    violations = []
    required = [
        REPO_ROOT / "LICENSE",
        REPO_ROOT / "LICENSES" / "DisplayDJ.txt",
        REPO_ROOT / "LICENSES" / "VibeDisplay.txt",
        REPO_ROOT / "LICENSES" / "MediaKeyTap.txt",
    ]
    for path in required:
        if not path.is_file() or path.stat().st_size == 0:
            violations.append(f"Missing or empty required license file: {path.relative_to(REPO_ROOT)}")
    return violations


def audit_code_doc_references() -> list[str]:
    violations = []
    doc_ref_re = re.compile(r"docs/[A-Za-z0-9._-]+\.md")
    for directory in (SOURCES_DIR, REPO_ROOT / "Tests"):
        for path in _swift_files(directory):
            rel_path = path.relative_to(REPO_ROOT)
            txt = path.read_text(encoding="utf-8", errors="replace")
            for m in doc_ref_re.finditer(txt):
                target = REPO_ROOT / m.group(0)
                if not target.is_file():
                    line_no = txt[: m.start()].count("\n") + 1
                    violations.append(f"{rel_path}:{line_no}: broken doc reference '{m.group(0)}'.")
    return violations


def audit_doc_links_and_hygiene(check_links: bool = True) -> list[str]:
    violations = []
    md_files = [
        p for p in REPO_ROOT.glob("*.md")
    ]
    docs_dir = REPO_ROOT / "docs"
    if docs_dir.exists():
        md_files.extend(docs_dir.glob("*.md"))
    pr_tmpl = REPO_ROOT / ".github" / "pull_request_template.md"
    if pr_tmpl.exists():
        md_files.append(pr_tmpl)

    link_re = re.compile(r'\[[^\]]+\]\(([^)#\s]+)(?:#[^)]*)?\)')
    bearer_re = re.compile(r'Bearer\s+[A-Za-z0-9._-]{24,}')

    for path in sorted(md_files):
        rel_path = path.relative_to(REPO_ROOT)
        txt = path.read_text(encoding="utf-8", errors="replace")
        if bearer_re.search(txt):
            violations.append(f"{rel_path}: possible hardcoded Bearer token in documentation.")
        if check_links:
            for m in link_re.finditer(txt):
                target = m.group(1)
                if target.startswith(("http://", "https://", "mailto:")):
                    continue
                resolved = (path.parent / target).resolve()
                if not resolved.exists():
                    violations.append(f"{rel_path}: broken relative link target '{target}'.")
    return violations


def run_tests() -> bool:
    print("Running swift test...")
    proc = subprocess.run(["swift", "test"], cwd=REPO_ROOT, capture_output=True, text=True)
    if proc.returncode != 0:
        print(proc.stderr)
        return False
    return True


def main():
    print(f"Auditing DisplayDJ guidelines in: {REPO_ROOT}")
    errors = []
    errors.extend(audit_ui_texts())
    errors.extend(audit_package_boundaries())
    errors.extend(audit_product_boundaries())
    errors.extend(audit_hardware_safety())
    errors.extend(audit_interaction_contracts())
    errors.extend(audit_licenses())
    errors.extend(audit_code_doc_references())
    errors.extend(audit_doc_links_and_hygiene(check_links=True))

    if errors:
        print("\n❌ Guideline audit failed with violations:")
        for err in errors:
            print(f"  - {err}")
        sys.exit(1)

    print("✔ UI, architecture, safety, interaction, and license audits passed.")

    if "--quick" not in sys.argv:
        if not run_tests():
            print("❌ Swift tests failed.")
            sys.exit(1)
        print("✔ All Swift tests passed.")

    print("\n✅ All DisplayDJ guidelines and checks passed.")


if __name__ == "__main__":
    main()
