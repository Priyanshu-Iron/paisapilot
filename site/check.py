"""Check the static source, or pass the assembled project directory to check the demo too."""

from html.parser import HTMLParser
import json
from pathlib import Path
import re
import struct
import sys
from urllib.parse import urljoin
import xml.etree.ElementTree as ET

HOME = "https://priyanshu-iron.github.io/paisapilot/"
DEMO = HOME + "demo/"
REPO = "https://github.com/Priyanshu-Iron/paisapilot"
RELEASE = REPO + "/releases/download/v0.3.1/"
DOWNLOADS = (RELEASE + "paisapilot-v0.3.1.apk", RELEASE + "SHA256SUMS")


def require(ok, message):
    if not ok:
        raise SystemExit(message)


class Page(HTMLParser):
    def __init__(self, root):
        super().__init__()
        self.source = (root / "index.html").read_text(encoding="utf-8")
        self.tags = []
        self.feed(self.source)
        self.close()
        self.meta = {a.get("name", a.get("property")): a.get("content")
                     for a in self.all("meta")}

    def handle_starttag(self, tag, attrs):
        self.tags.append((tag, dict(attrs)))

    def all(self, name):
        return [attrs for tag, attrs in self.tags if tag == name]


def local(root, ref):
    path = root / ref
    require(not ref.startswith("/") and ":" not in ref
            and path.resolve().is_relative_to(root.resolve())
            and path.is_file() and path.stat().st_size, f"Missing or nonlocal asset: {ref}")


def landing(root):
    page = Page(root)
    require(len(page.all("h1")) == 1 and page.all("html")[0].get("lang"), "Check headings and lang")
    require(page.meta["description"] and page.meta["viewport"] and page.all("title"), "Missing metadata")
    require(page.meta["og:url"] == HOME and page.meta["robots"].startswith("index,"), "Check indexing")
    require(not page.all("base") and not (root / "robots.txt").exists(), "Keep URLs project-relative")
    canonical = [a["href"] for a in page.all("link") if a["rel"] == "canonical"]
    require(canonical == [HOME], "Incorrect canonical")
    sitemap = ET.parse(root / "sitemap.xml")
    require([e.text for e in sitemap.findall(".//{*}loc")] == [HOME], "Check sitemap")
    require(page.meta["og:image"] == HOME + "assets/social.png" and page.meta["og:image:alt"],
            "Check social preview and alt text")
    size = struct.unpack(">II", (root / "assets/social.png").read_bytes()[16:24])
    require(size == (1200, 630), "Incorrect social image dimensions")
    require(page.all("script") == [{"type": "application/ld+json"}], "Unexpected script")
    data = json.loads(page.source.split('type="application/ld+json">')[1].split("</script>")[0])
    require(data["url"] == DEMO and data["@type"] == "WebApplication", "Check app metadata")

    ids = [a["id"] for _, a in page.tags if "id" in a]
    require(len(set(ids)) == len(ids), "Duplicate id")
    links = [a["href"] for a in page.all("a")]
    require("demo/" in links, "Demo link missing")
    for href in DOWNLOADS:
        require(href in links, f"Release link missing: {href}")
    for href in links + [a["href"] for a in page.all("use")]:
        require(href in (REPO, *DOWNLOADS) or (href == "demo/" and urljoin(HOME, href) == DEMO)
                or (href.startswith("#") and href[1:] in ids), f"Unexpected destination: {href}")
    for img in page.all("img"):
        require("alt" in img and img.get("width") and img.get("height"), "Check image markup")
    for tag, attrs in page.tags:
        if "src" in attrs:
            local(root, attrs["src"])
        if tag == "link" and attrs["rel"] != "canonical":
            local(root, attrs["href"])
    css = (root / "style.css").read_text()
    require("@import" not in css, "Unexpected stylesheet import")
    for ref in re.findall(r'url\(([^)]+)\)', css):
        local(root, ref.strip("\"' "))
    ET.parse(root / "assets/scene.svg")
    print("Landing page, assets, links, social metadata and sitemap passed.")


def home_link(root):
    """The way home is plain HTML beside Flutter's host, so it needs neither the app nor history."""
    page = Page(root)
    links = page.all("a")
    labels = re.findall(r"<a\b[^>]*>(.*?)</a>", page.source, re.S)
    require(len(links) == len(labels) == 1 and "Back to Home" in labels[0], "Demo needs one Back to Home link")
    require(urljoin(DEMO, links[0].get("href", "")) == HOME, "Back to Home must open the project page")
    require(not links[0].keys() & {"onclick", "target", "tabindex", "hidden", "aria-hidden"},
            "Back to Home must stay a normal keyboard-accessible link")
    host = re.search(r'hostElement:\s*document\.getElementById\("([\w-]+)"\)',
                     (root / "flutter_bootstrap.js").read_text(encoding="utf-8"))
    require(host and f'<div id="{host[1]}"></div>' in page.source, "Flutter needs its own empty host element")
    # Flutter only manages the viewport tag when it owns the full page.
    require("width=device-width" in page.meta.get("viewport", ""), "Demo needs a mobile viewport")
    print("Demo home link and Flutter host passed.")


def demo(root):
    page = Page(root)
    require(page.all("base") == [{"href": "/paisapilot/demo/"}], "Wrong demo base")
    require(page.meta["robots"].startswith("noindex"), "Demo must be excluded from indexing")
    for tag, attrs in page.tags:
        if tag in ("script", "link", "img"):
            local(root, attrs.get("src") or attrs["href"])
    loader = (root / "flutter_bootstrap.js").read_text()
    require(re.search(r'"useLocalCanvasKit"\s*:\s*true', loader), "Renderer must use local assets")
    main = re.search(r'"mainJsPath"\s*:\s*"([^"]+)"', loader)
    require(main, "Missing Flutter entry point")
    for asset in (main[1], "canvaskit/canvaskit.wasm",
                  "assets/assets/shared/canonical_week.json", "assets/assets/shared/purpose_hints.json",
                  "assets/assets/shared/strategies.json", "assets/assets/demo/NotoSansDevanagari-Regular.ttf",
                  "assets/assets/voice/voice.json"):
        local(root, asset)
    voice = json.loads((root / "assets/assets/voice/voice.json").read_text(encoding="utf-8"))
    for clip in voice["samples"] + voice["passages"]:
        local(root, "assets/assets/voice/" + clip["recording"])
    policy = [a["content"] for a in page.all("meta") if a.get("http-equiv") == "Content-Security-Policy"]
    require(policy and "connect-src 'self' blob: data:;" in policy[0], "Demo may only load its own files")
    code = (root / main[1]).read_text(encoding="utf-8")
    require("sample-gateway.invalid" in code and "onrender.com" not in code,
            "The published demo must use the pretend gateway")
    manifest = json.loads((root / "manifest.json").read_text())
    require(urljoin(DEMO, manifest["start_url"]) == DEMO, "Home screen must open the sample")
    for icon in manifest["icons"]:
        local(root, icon["src"])
    print("Demo base, indexing, local renderer, pretend gateway, sample data and manifest passed.")


if __name__ == "__main__":
    if len(sys.argv) == 1:
        site = Path(__file__).resolve().parent
        landing(site / "public")
        home_link(site.parent / "app/web")
    else:
        project = Path(sys.argv[1])
        landing(project)
        demo(project / "demo")
        home_link(project / "demo")
