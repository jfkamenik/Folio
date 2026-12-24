"""Small, serial client for arXiv daily RSS and individual Atom records.

Release dates come from the announcement, never the download clock. The
individual record API gives the *submission* date, appropriate for seed papers.
https://info.arxiv.org/help/rss.html
https://info.arxiv.org/help/api/tou.html
"""

import re
import threading
import time
import unicodedata
import xml.etree.ElementTree as ET
from datetime import date, datetime, timedelta
from email.utils import parsedate_to_datetime
from http.client import HTTPException
from urllib.error import HTTPError, URLError
from urllib.request import Request, urlopen
from zoneinfo import ZoneInfo


# https://arxiv.org/category_taxonomy plus whole-archive feeds.
CATEGORIES = tuple("""
astro-ph astro-ph.CO astro-ph.EP astro-ph.GA astro-ph.HE astro-ph.IM astro-ph.SR
cond-mat cond-mat.dis-nn cond-mat.mes-hall cond-mat.mtrl-sci cond-mat.other
cond-mat.quant-gas cond-mat.soft cond-mat.stat-mech cond-mat.str-el cond-mat.supr-con
cs cs.AI cs.AR cs.CC cs.CE cs.CG cs.CL cs.CR cs.CV cs.CY cs.DB cs.DC cs.DL cs.DM
cs.DS cs.ET cs.FL cs.GL cs.GR cs.GT cs.HC cs.IR cs.IT cs.LG cs.LO cs.MA cs.MM
cs.MS cs.NA cs.NE cs.NI cs.OH cs.OS cs.PF cs.PL cs.RO cs.SC cs.SD cs.SE cs.SI cs.SY
econ econ.EM econ.GN econ.TH eess eess.AS eess.IV eess.SP eess.SY
gr-qc hep-ex hep-lat hep-ph hep-th math-ph
math math.AC math.AG math.AP math.AT math.CA math.CO math.CT math.CV math.DG math.DS
math.FA math.GM math.GN math.GR math.GT math.HO math.IT math.KT math.LO math.MG
math.MP math.NA math.NT math.OA math.OC math.PR math.QA math.RA math.RT math.SG math.SP math.ST
nlin nlin.AO nlin.CD nlin.CG nlin.PS nlin.SI nucl-ex nucl-th
physics physics.acc-ph physics.ao-ph physics.app-ph physics.atm-clus physics.atom-ph
physics.bio-ph physics.chem-ph physics.class-ph physics.comp-ph physics.data-an
physics.ed-ph physics.flu-dyn physics.gen-ph physics.geo-ph physics.hist-ph
physics.ins-det physics.med-ph physics.optics physics.plasm-ph physics.pop-ph
physics.soc-ph physics.space-ph
q-bio q-bio.BM q-bio.CB q-bio.GN q-bio.MN q-bio.NC q-bio.OT q-bio.PE q-bio.QM q-bio.SC q-bio.TO
q-fin q-fin.CP q-fin.EC q-fin.GN q-fin.MF q-fin.PM q-fin.PR q-fin.RM q-fin.ST q-fin.TR
quant-ph stat stat.AP stat.CO stat.ME stat.ML stat.OT stat.TH
""".split())
_SUBJECTS = {code.lower(): code for code in CATEGORIES}


def validate_categories(categories: list[str]) -> list[str]:
    """Restore canonical capitalization, deduplicate and reject invalid codes."""
    if not isinstance(categories, (list, tuple)) or not categories:
        raise ValueError("Choose at least one arXiv subject, such as hep-ph.")
    result = []
    for value in categories:
        category = _SUBJECTS.get(value.strip().lower()) if isinstance(value, str) else None
        if not category:
            raise ValueError(f"Unknown arXiv subject “{str(value)[:50]}”. Use a code such as hep-ph or cs.LG.")
        if category not in result:
            result.append(category)
    return result


_ID = re.compile(
    r"(?:(?:https?://)?(?:(?:www\.|export\.)?arxiv\.org/(?:abs|pdf|html)/|doi\.org/10\.48550/arxiv\.)|arxiv:\s*)?"
    r"(?P<id>\d{2}(?:0[1-9]|1[0-2])\.\d{4,5}|[a-z-]+(?:\.[a-z-]+)?/\d{7})"
    r"(?:v[1-9]\d*)?(?:\.pdf)?/?(?:[?#].*)?", re.I | re.ASCII
)


def normalize_id(value: str) -> str:
    """Extract a stable ID. A user-provided URL is never requested directly."""
    match = _ID.fullmatch(value.strip()) if isinstance(value, str) else None
    if not match:
        raise ValueError("Enter an arXiv ID (e.g. 1706.03762) or an arXiv abstract or PDF link.")
    # Old-style identifiers sometimes include a subject class (math.GT).
    archive, separator, number = match["id"].lower().partition("/")
    return archive.split(".")[0] + "/" + number if separator else archive


_request_lock = threading.Lock()
_next_request = 0.0
_LIMIT = 32 * 1024 * 1024


def _xml(url):
    """Use one connection, spaced by at least three seconds between requests."""
    global _next_request
    request = Request(url, headers={"User-Agent": "Folio/1.0 (personal arXiv reader)"})
    with _request_lock:
        delay = _next_request - time.monotonic()
        if delay > 0:
            time.sleep(delay)
        _next_request = time.monotonic() + 3.1
        try:
            with urlopen(request, timeout=20) as response:
                data = response.read(_LIMIT + 1)
        except HTTPError as exc:
            exc.close()
            if exc.code == 429:
                raise ValueError("arXiv is limiting requests. Please try again later.") from exc
            raise ValueError(f"arXiv returned HTTP {exc.code}. Please try again later.") from exc
        except (URLError, OSError, HTTPException) as exc:
            raise ValueError("Could not reach arXiv. Check your internet connection and try again.") from exc
    if len(data) > _LIMIT:
        raise ValueError("This arXiv feed is too large. Try narrower subjects.")
    try:
        return ET.fromstring(data)
    except (ET.ParseError, LookupError) as exc:
        raise ValueError("arXiv returned an unreadable feed. Please try again later.") from exc


def _clean(text):
    return " ".join((text or "").split())


# Convert the common TeX diacritics in arXiv's author metadata only. Never
# reinterpret mathematical commands in the abstract or title.
_ACCENTS = {
    "'": "\u0301", "`": "\u0300", "^": "\u0302", '"': "\u0308", "~": "\u0303",
    "=": "\u0304", ".": "\u0307", "u": "\u0306", "v": "\u030c", "H": "\u030b",
    "c": "\u0327", "k": "\u0328", "r": "\u030a", "d": "\u0323",
}
_LETTERS = {"i": "ı", "l": "ł", "L": "Ł", "ss": "ß", "o": "ø", "O": "Ø",
            "ae": "æ", "AE": "Æ", "aa": "å", "AA": "Å", "DJ": "Đ", "dj": "đ"}


def _author(text):
    text = _clean(text)
    if "\\" in text:
        text = re.sub(r"""\\(['`^"~=.]|[uvHckrd](?=[\s{]))\s*\{?\\?([A-Za-z])\}?""",
                      lambda m: m[2] + _ACCENTS[m[1]], text)
        text = re.sub(r"\\([A-Za-z]+)", lambda m: _LETTERS.get(m[1], m[0]), text)
        text = text.replace("{", "").replace("}", "")
    return unicodedata.normalize("NFC", text)


def _rss_authors(item):
    authors = []
    for element in item.findall("{*}creator"):
        # Remove parenthesized affiliations before splitting comma-delimited
        # names. An institution may itself contain several commas.
        text = re.sub(r"\s*\([^()]*(?:\([^()]*\)[^()]*)*\)", "", element.text or "")
        for part in text.split(","):
            name = _author(part)
            if authors and re.fullmatch(r"(?i)(?:jr|sr|ii|iii|iv)\.?", name):
                authors[-1] += ", " + name
            elif name:
                authors.append(name)
    return authors


def _release(value):
    try:
        return parsedate_to_datetime(value or "").date().isoformat()
    except (ValueError, TypeError, OverflowError) as exc:
        raise ValueError("Missing or invalid arXiv announcement date.") from exc


def _daily_paper(item, release):
    description = _clean(item.findtext("description"))
    header = re.match(r"arxiv:\S+\s+Announce Type:\s*(\S+)\s+Abstract:\s*", description, re.I)
    kind = _clean(item.findtext("{*}announce_type")) or (header[1] if header else "")
    if kind.lower().startswith("replace"):
        return None
    if kind.lower() not in ("new", "cross"):
        raise ValueError("Unknown announcement type.")
    if item.findtext("pubDate") and _release(item.findtext("pubDate")) != release:
        raise ValueError("Mismatched announcement date.")
    identifier = normalize_id(item.findtext("link"))
    title = _clean(item.findtext("title"))
    abstract = description[header.end():] if header else description
    categories = [_clean(node.text) for node in item.findall("category") if _clean(node.text)]
    if not title or not abstract or not categories:
        raise ValueError("Missing paper metadata.")
    return dict(id=identifier, title=title, abstract=abstract,
                authors=_rss_authors(item), date=release, categories=categories)


def _expected_date():
    today = datetime.now(ZoneInfo("America/New_York")).date()
    return (today - timedelta(days=max(0, today.weekday() - 4))).isoformat()


def fetch(categories: list[str]) -> dict:
    """Fetch new papers, including cross-listings, for one announcement day."""
    categories = validate_categories(categories)
    # A combined feed lets arXiv handle cross-listing and reduces API traffic.
    pending = [categories[i:i + 16] for i in range(0, len(categories), 16)]
    warnings, batches = [], []
    while pending:
        group = pending.pop(0)
        label = ", ".join(group)
        try:
            channel = _xml("https://rss.arxiv.org/rss/" + "+".join(group)).find("channel")
            if channel is None:
                raise ValueError("Missing arXiv RSS channel.")
            release = _release(channel.findtext("pubDate"))
            items = channel.findall("item")
        except ValueError as exc:
            warnings.append(f"{label} — {exc}")
            if isinstance(exc.__cause__, HTTPError) and exc.__cause__.code == 429:
                if pending:
                    warnings.append("Further subjects skipped until the rate limit clears.")
                break
            continue
        if len(items) >= 2000:  # arXiv's documented multi-category cap
            if len(group) > 1:
                cut = len(group) // 2
                pending[:0] = [group[:cut], group[cut:]]
                continue
            warnings.append(f"{label} reached the 2,000-record RSS limit. Some papers may be missing.")
        batches.append((release, label, items))
    if not batches:
        raise ValueError(" ".join(warnings))

    newest = max(release for release, _, _ in batches)
    if newest < _expected_date():
        warnings.append(f"The latest arXiv announcement is dated {newest}. No newer release was returned.")
    papers = {}
    for release, label, items in batches:
        if release != newest:
            warnings.append(f"{label} returned {release} and was omitted from the {newest} list.")
            continue
        skipped = 0
        for item in items:
            try:
                paper = _daily_paper(item, release)
            except ValueError:
                skipped += 1
                continue
            if paper:
                stored = papers.setdefault(paper["id"], paper)
                if stored is not paper:
                    stored["categories"] = list(dict.fromkeys(stored["categories"] + paper["categories"]))
        if skipped:
            warnings.append(f"{label} — skipped {skipped} malformed or out-of-date announcement(s).")
    return {"papers": list(papers.values()), "date": newest, "warnings": warnings}


def atom_paper(entry: ET.Element) -> dict:
    """Convert one arXiv API entry, preserving all author names."""
    identifier = normalize_id(entry.findtext("{*}id"))
    title = _clean(entry.findtext("{*}title"))
    abstract = _clean(entry.findtext("{*}summary"))
    published = _clean(entry.findtext("{*}published"))[:10]
    try:
        date.fromisoformat(published)
    except ValueError as exc:
        raise ValueError("arXiv returned an invalid publication date.") from exc
    if not title or not abstract:
        raise ValueError("arXiv returned incomplete metadata for this paper.")
    authors = [_author(node.text) for node in entry.findall("{*}author/{*}name") if node.text]
    classes = [node.get("term") for tag in ("primary_category", "category")
               for node in entry.findall("{*}" + tag) if node.get("term")]
    return dict(id=identifier, title=title, abstract=abstract, authors=authors,
                date=published, categories=list(dict.fromkeys(classes)))


def lookup(arxiv_id_or_url: str) -> dict:
    """Resolve a seed to its latest abstract and original submission date."""
    identifier = normalize_id(arxiv_id_or_url)
    root = _xml("https://export.arxiv.org/api/query?id_list=" + identifier)
    entry = root.find("{*}entry")
    if entry is None or normalize_id(entry.findtext("{*}id")) != identifier:
        raise ValueError(f"No paper found for arXiv:{identifier}. Check the ID.")
    return atom_paper(entry)
