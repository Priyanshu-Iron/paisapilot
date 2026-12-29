"""Check the static source, or pass the assembled project directory to check both web apps too."""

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
LIVE = HOME + "live/"
PRIVACY = HOME + "privacy/"
GATEWAY = "https://paisapilot-gateway.onrender.com"
# Only named in Flutter's own messages. The page's policy stops the app from reaching them.
FLUTTER = {"https://" + host for host in (
    "api.flutter.dev", "docs.flutter.dev", "flutter.dev", "fonts.gstatic.com", "pub.dev")}
# A Sarvam key, or an access code or trial for the gateway.
SECRET = re.compile(r"\bsk_[A-Za-z0-9_]{8,}|\b[2-9a-km-np-z]{4}(?:-[2-9a-km-np-z]{4}){6}\b")
REPO = "https://github.com/Priyanshu-Iron/paisapilot"
RELEASE = REPO + "/releases/download/v0.5.5/"
# The web demo's fonts, one for each script a language is written in.
SCRIPTS = ("Devanagari", "Bengali", "Telugu", "Tamil", "Gujarati", "Kannada", "Malayalam", "Gurmukhi",
           "Oriya")
DOWNLOADS = (RELEASE + "paisapilot-v0.5.5.apk", RELEASE + "SHA256SUMS")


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
    require([e.text for e in sitemap.findall(".//{*}loc")] == [HOME, PRIVACY], "Check sitemap")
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
    require("demo/" in links and "live/" in links, "Demo or live link missing")
    require(links.count("privacy/") >= 2, "The privacy policy needs a link in its section and the footer")
    for href in DOWNLOADS:
        require(href in links, f"Release link missing: {href}")
    for href in links + [a["href"] for a in page.all("use")]:
        require(href in (REPO, REPO + "/releases", *DOWNLOADS) or href in ("demo/", "live/", "privacy/")
                or (href.startswith("#") and href[1:] in ids), f"Unexpected destination: {href}")
    for img in page.all("img"):
        require("alt" in img and img.get("width") and img.get("height"), "Check image markup")
    videos = page.all("video")
    require(len(videos) == 1, "Needs the demo video")
    for video in videos:
        require("controls" in video and "autoplay" not in video and video.get("preload") == "none"
                and video.get("width") and video.get("height") and video.get("aria-label"),
                "The video must wait for a tap, and have a size and a name")
        local(root, video.get("poster", ""))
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


def privacy(root):
    """The policy. A Flutter test checks that its words are the ones in the app."""
    page = Page(root / "privacy")
    require(page.all("html")[0].get("lang") and len(page.all("h1")) == 1, "Check headings and lang")
    require([a["lang"] for a in page.all("article")] == ["en", "hi"], "Needs English and Hindi")
    require(page.meta["description"] and page.meta["viewport"], "Missing metadata")
    canonical = [a["href"] for a in page.all("link") if a["rel"] == "canonical"]
    require(canonical == [PRIVACY], "Incorrect canonical")
    require(not page.all("script") and not page.all("form") and not page.all("iframe"),
            "The policy page only has words")
    ids = [a["id"] for _, a in page.tags if "id" in a]
    links = [a["href"] for a in page.all("a")]
    for href in links:
        require(href in ("../", REPO, REPO + "/issues", REPO + "/security",
                         "https://www.sarvam.ai/privacy-policy")
                or (href.startswith("#") and href[1:] in ids), f"Unexpected destination: {href}")
    for tag, attrs in page.tags:
        ref = attrs.get("src") or (tag == "link" and attrs["rel"] in ("icon", "stylesheet")
                                   and attrs["href"])
        if ref:
            require(ref.startswith("../"), f"Not the site's own file: {ref}")
            local(root, ref.removeprefix("../"))
    for source in (page.source, (root / "index.html").read_text(encoding="utf-8")):
        require("45 days by default" in source and "no end date until" in source,
                "Sarvam's pages give more than one period, so neither stands alone")
    print("Privacy policy, its links and its files passed.")


def home_link(root, page_url):
    """The way home is plain HTML beside Flutter's host, so it needs neither the app nor history."""
    page = Page(root)
    links = page.all("a")
    labels = re.findall(r"<a\b[^>]*>(.*?)</a>", page.source, re.S)
    require(len(links) == len(labels) == 1 and "Back to Home" in labels[0], "Needs one Back to Home link")
    require(urljoin(page_url, links[0].get("href", "")) == HOME, "Back to Home must open the project page")
    require(not links[0].keys() & {"onclick", "target", "tabindex", "hidden", "aria-hidden"},
            "Back to Home must stay a normal keyboard-accessible link")
    host = re.search(r'hostElement:\s*document\.getElementById\("([\w-]+)"\)',
                     (root / "flutter_bootstrap.js").read_text(encoding="utf-8"))
    require(host and f'<div id="{host[1]}"></div>' in page.source, "Flutter needs its own empty host element")
    # Flutter only manages the viewport tag when it owns the full page.
    require("width=device-width" in page.meta.get("viewport", ""), "Needs a mobile viewport")
    print("Home link and Flutter host passed.")


def web_app(root, page_url, reach, addresses, assets):
    """[reach] is what its policy allows, and [addresses] is all it may name besides Flutter's own."""
    page = Page(root)
    require(page.all("base") == [{"href": page_url.removeprefix("https://priyanshu-iron.github.io")}],
            "Wrong base")
    require(page.meta["robots"].startswith("noindex"), "Must be excluded from indexing")
    for tag, attrs in page.tags:
        if tag in ("script", "link", "img"):
            local(root, attrs.get("src") or attrs["href"])
    loader = (root / "flutter_bootstrap.js").read_text()
    require(re.search(r'"useLocalCanvasKit"\s*:\s*true', loader), "Renderer must use local assets")
    main = re.search(r'"mainJsPath"\s*:\s*"([^"]+)"', loader)
    require(main, "Missing Flutter entry point")
    for asset in (main[1], "canvaskit/canvaskit.wasm",
                  "assets/assets/shared/purpose_hints.json", "assets/assets/shared/strategies.json",
                  *(f"assets/assets/demo/NotoSans{script}-Regular.ttf" for script in SCRIPTS),
                  *assets):
        local(root, asset)
    samples = json.loads((root / "assets/assets/samples/samples.json").read_text(encoding="utf-8"))
    for name in [f for image in samples["images"] for f in image["files"]]:
        local(root, "assets/assets/samples/" + name)
    for clip in samples["recordings"]:
        local(root, "assets/assets/voice/" + clip["file"])
    policy = [a["content"] for a in page.all("meta") if a.get("http-equiv") == "Content-Security-Policy"]
    require(policy == [f"connect-src {' '.join(("'self' blob: data:", *reach))}; "
                       "font-src 'self' blob: data:"], "May only load its own files and " + str(reach))
    code = (root / main[1]).read_text(encoding="utf-8")
    named = set(re.findall(r"(?:https?|wss?)://[A-Za-z0-9.-]+", code))
    require(named - FLUTTER == addresses, f"Unexpected addresses: {named - FLUTTER ^ addresses}")
    manifest = json.loads((root / "manifest.json").read_text())
    require(urljoin(page_url, manifest["start_url"]) == page_url, "Home screen must open the page")
    for icon in manifest["icons"]:
        local(root, icon["src"])
    print("Base, indexing, local renderer, addresses, samples and manifest passed.")


def demo(root):
    web_app(root, DEMO, (), {"https://sample-gateway.invalid", "https://api.sarvam.ai"},
            ("assets/assets/shared/canonical_week.json", "assets/assets/shared/save_month.json",
             "assets/assets/voice/voice.json"))
    voice = json.loads((root / "assets/assets/voice/voice.json").read_text(encoding="utf-8"))
    for clip in voice["samples"] + voice["passages"]:
        local(root, "assets/assets/voice/" + clip["recording"])
    require("onrender.com" not in (root / "main.dart.js").read_text(encoding="utf-8"),
            "The published demo must use the pretend gateway")


def live(root):
    web_app(root, LIVE, (GATEWAY,), {GATEWAY}, ())
    for path in root.rglob("*"):
        if path.suffix in (".js", ".json", ".html"):
            require(not SECRET.search(path.read_text(encoding="utf-8")), f"Looks like a key: {path}")
    print("Nothing on the live page looks like a key.")


if __name__ == "__main__":
    if len(sys.argv) == 1:
        site = Path(__file__).resolve().parent
        landing(site / "public")
        privacy(site / "public")
        home_link(site.parent / "app/web", DEMO)
    else:
        project = Path(sys.argv[1])
        landing(project)
        privacy(project)
        for page, url, check in (("demo", DEMO, demo), ("live", LIVE, live)):
            check(project / page)
            home_link(project / page, url)
