#!/usr/bin/env python3
"""Compose GitHub Release notes for TailMesh from CHANGELOG.zh-CN.md / CHANGELOG.md (with git log fallback)."""
import argparse
import os
import re
import subprocess
import sys


def extract_section(path: str, version: str) -> str:
    if not os.path.exists(path):
        return ""
    text = open(path, encoding="utf-8").read()
    # Match `## v0.3.0 - ...` or `## 0.3.0 - ...` or `## [0.3.0] ...`
    v_esc = re.escape(version.lstrip("v"))
    pat = re.compile(rf"^##\s+\[?v?{v_esc}\]?(?:\s|$).*$", re.MULTILINE)
    m = pat.search(text)
    if not m:
        return ""
    start = m.end()
    nxt = re.search(r"^##\s+", text[start:], re.MULTILINE)
    body = text[start : start + nxt.start()] if nxt else text[start:]
    return body.strip()


def git_fallback_notes(tag: str) -> str:
    try:
        tags = subprocess.check_output(
            ["git", "tag", "--list", "v[0-9]*", "--sort=-v:refname"], text=True
        ).splitlines()
        prev = next((t for t in tags if t != tag), "")
        rng = f"{prev}..HEAD" if prev else "HEAD"
        commits = subprocess.check_output(
            ["git", "log", "--no-merges", "--pretty=format:- %s (`%h`)", rng], text=True
        ).strip()
        return f"### Changes\n{commits}" if commits else "### Changes\n- Maintenance release."
    except Exception:
        return "### Changes\n- Release build."


def read_checksums(dist_dir: str, tag: str) -> str:
    sums_path = os.path.join(dist_dir, "SHA256SUMS.txt")
    if os.path.exists(sums_path):
        content = open(sums_path, encoding="utf-8").read().strip()
        if content:
            return content
    return ""


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--version", required=True, help="Version without leading v (e.g. 0.3.0)")
    ap.add_argument("--repo", default="zxfccmm4/TailMesh")
    ap.add_argument("--dist-dir", default="dist")
    ap.add_argument("--root", default=".")
    ap.add_argument("--output", required=True)
    args = ap.parse_args()

    version = args.version.lstrip("v")
    tag = f"v{version}"

    zh_notes = extract_section(os.path.join(args.root, "CHANGELOG.zh-CN.md"), version)
    en_notes = extract_section(os.path.join(args.root, "CHANGELOG.md"), version)

    parts = []
    if zh_notes and en_notes:
        parts.append(zh_notes)
        parts.append("\n---\n")
        parts.append("<details>\n<summary>English Release Notes</summary>\n\n" + en_notes + "\n\n</details>")
    elif zh_notes:
        parts.append(zh_notes)
    elif en_notes:
        parts.append(en_notes)
    else:
        parts.append(git_fallback_notes(tag))

    ipa_name = f"TailMesh-{tag}.ipa"
    dmg_name = f"TailMesh-{tag}-macOS.dmg"

    downloads = [
        "---",
        "### Downloads / 下载说明",
        f"- **iOS / iPadOS (`{ipa_name}`)**: 未签名侧载安装包（Unsigned IPA），支持使用 TrollStore、AltStore、SideStore、Sideloadly 或 Feather 签名安装。",
        f"- **macOS (`{dmg_name}`)**: 通用架构（Apple Silicon + Intel）Ad-Hoc 签名镜像；首次打开如遇 Gatekeeper 提示，请右键选择「打开」或在终端执行 `xattr -cr /Applications/TailMesh.app`。",
    ]

    sums = read_checksums(args.dist_dir, tag)
    if sums:
        downloads.extend(["", "### SHA-256", "```text", sums, "```"])

    # Add compare link if a previous tag exists
    try:
        tags = subprocess.check_output(
            ["git", "tag", "--list", "v[0-9]*", "--sort=-v:refname"], text=True
        ).splitlines()
        prev = next((t for t in tags if t != tag), "")
        if prev:
            downloads.extend(["", f"**Full Changelog**: https://github.com/{args.repo}/compare/{prev}...{tag}"])
    except Exception:
        pass

    parts.append("\n".join(downloads))

    os.makedirs(os.path.dirname(os.path.abspath(args.output)), exist_ok=True)
    with open(args.output, "w", encoding="utf-8") as f:
        f.write("\n\n".join(parts).strip() + "\n")


if __name__ == "__main__":
    main()
