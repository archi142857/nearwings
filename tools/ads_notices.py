#!/usr/bin/env python3
"""광고가 든 판(tools/build_aab.sh ads)의 '출처와 라이선스'에 넣을 글을 만든다: 구글 광고 SDK와 딸려 온 라이브러리의 오픈소스 알림.

사용법: tools/ads_notices.py <광고가 든 AAB>       game/assets/licenses/ads_android.json을 새로 쓴다
        tools/ads_notices.py --check <AAB>         AAB에 든 알림이 그 AAB의 라이브러리와 맞는지 본다 (tools/aab_check.py도 본다)

AAB에는 들어간 라이브러리와 판의 목록이 있다(BUNDLE-METADATA의 dependencies.pb). 그 파일들을 Gradle이 받아 둔 곳에서 찾아 읽는다.
- 구글의 라이브러리는 제 안에 든 오픈소스의 알림을 third_party_licenses.txt에 담고 있다. 이름마다 시작과 길이는 .json에 있다.
- 모든 라이브러리의 이름과 라이선스는 POM에서 읽는다. Apache-2.0의 글은 엔진 것과 함께 앱에 있다. 글을 따로 줘야 하는데 알림에도 없으면 멈춘다.
같은 글이 되풀이되므로(모두 170만 자) 앞에 나온 글이 또 나오면 어디와 같은지만 적는다. 낱말은 그대로 두고 줄바꿈과 주석 표시만 고친다.
"""
import json
import os
import re
import sys
import xml.etree.ElementTree as ET
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "game/assets/licenses/ads_android.json"
SAME = 600        # 이만큼(글자)은 이어서 같아야 앞의 글을 가리킨다. 짧은 것까지 가리키면 읽기 어렵다
GRAM = 8          # 앞의 글에서 같은 자리를 찾을 때 보는 낱말 수
LONG_LINE = 35    # 이보다 긴 줄은 문장 가운데서 끊긴 것으로 보고 다음 줄과 잇는다 (core/credits.gd의 flow와 같다)
RULE = re.compile(r"^[-=*_#/ ]*[-=*_#/]{4,}[-=*_#/ ]*$")
NAME_RULE = "-" * 20   # 크로넷 알림은 이 줄 둘 사이에 부품의 이름을 적는다
ITEM = re.compile(r"^([o*•-] |\(?[0-9a-zA-Z]{1,3}[.)] |Copyright (\(c\)|©|[0-9]))")
MARK = re.compile(r"^(//+|/\*+|\*+/|#+)\s?")
# POM의 라이선스 가운데 글을 따로 줘야 하는 것 → 그 글이 들어 있는 구글 알림의 이름
NOTICE_OF = {
    "com.google.protobuf": "Protocol Buffers for Java",
    "org.checkerframework": "Checker Framework Annotations",
    "org.chromium.net": "Cronet",
    "org.codehaus.mojo": "Animal Sniffer",
}


# ---- AAB의 라이브러리 목록 ----

def _varint(b: bytes, i: int) -> tuple[int, int]:
    n = shift = 0
    while True:
        c = b[i]
        i += 1
        n |= (c & 127) << shift
        shift += 7
        if c < 128:
            return n, i


def _fields(b: bytes):
    """프로토콜 버퍼 한 덩이의 [번호, 값]들."""
    i = 0
    while i < len(b):
        key, i = _varint(b, i)
        kind = key & 7
        if kind == 0:
            v, i = _varint(b, i)
        elif kind == 2:
            n, i = _varint(b, i)
            v, i = b[i:i + n], i + n
        else:
            size = {1: 8, 5: 4}[kind]
            v, i = b[i:i + size], i + size
        yield key >> 3, v


def libraries(aab: Path) -> list[str]:
    """AAB에 든 라이브러리: '묶음:이름:판' 차례대로."""
    out = set()
    with zipfile.ZipFile(aab) as z:
        data = z.read("BUNDLE-METADATA/com.android.tools.build.libraries/dependencies.pb")
    for no, lib in _fields(data):
        if no != 1:
            continue
        for part, maven in _fields(lib):
            if part == 1:
                f = {k: v.decode() for k, v in _fields(maven) if isinstance(v, bytes)}
                out.add(f"{f[1]}:{f[2]}:{f[5]}")
    return sorted(out)


# ---- Gradle이 받아 둔 파일 ----

def _cache() -> Path:
    if os.environ.get("NEARWINGS_GRADLE"):
        base = Path(os.environ["NEARWINGS_GRADLE"])
    elif os.name == "nt":
        base = Path("D:/nearwings-gradle")
    else:
        base = Path(os.environ.get("NEARWINGS_TOOLS") or Path.home() / "nearwings-tools") / "gradle"
    return base / "gradle-home/caches/modules-2/files-2.1"


def _file(cache: Path, lib: str, ext: str) -> Path | None:
    group, name, version = lib.split(":")
    hits = sorted((cache / group / name / version).glob(f"*/{name}-{version}{ext}"))
    return hits[0] if hits else None


def _pom_licenses(cache: Path, lib: str) -> list[str]:
    """POM에 적힌 라이선스 이름. 제 것에 없으면 부모 POM을 본다."""
    for _ in range(5):
        pom = _file(cache, lib, ".pom")
        if pom is None:
            return []
        root = ET.fromstring(re.sub(rb'xmlns="[^"]*"', b"", pom.read_bytes(), count=1))
        names = [n.text.strip() for n in root.findall("licenses/license/name") if n.text]
        if names:
            return names
        parent = root.find("parent")
        if parent is None:
            return []
        lib = ":".join(parent.findtext(k, "").strip() for k in ("groupId", "artifactId", "version"))
    return []


def _license(names: list[str]) -> str:
    joined = " / ".join(names)
    if re.search(r"apache", joined, re.I):
        return "Apache-2.0"
    if re.search(r"android software development kit", joined, re.I):
        return "Android Software Development Kit License (https://developer.android.com/studio/terms.html)"
    return joined


# ---- 글 ----

def _bare(lines: list[str]) -> list[str]:
    """이어진 줄 한 묶음에서 주석 표시(//, #, /* */)를 뗀다. *는 모든 줄 앞에 있을 때만 뗀다. 몇 줄에만 있으면 항목 표시다."""
    out = [MARK.sub("", l.strip()).rstrip() for l in lines]
    stars = [l for l in out if l]
    if len(stars) > 1 and all(l.startswith("*") for l in stars[1:]):
        out = [re.sub(r"^\*+\s?", "", l) for l in out]
    return [re.sub(r"\s*\*/$", "", l) for l in out]


def paragraphs(text: str) -> list[tuple[str, str]]:
    """글 하나를 [모양, 문단]들로. NAME_RULE 둘 사이의 한 줄은 제목(title)이다."""
    rows = [l.expandtabs(1).rstrip() for l in text.replace("\r\n", "\n").split("\n")]
    out: list[tuple[str, str]] = []
    block: list[str] = []

    def flush() -> None:
        nonlocal block
        lines = _bare(block)
        block = []
        cur, before = "", 0
        for l in lines + [""]:
            l = " ".join(l.split())
            if l == "":
                if cur:
                    out.append(("fine", cur))
                cur = ""
            elif cur == "":
                cur = l
            else:
                cur += (" " if before >= LONG_LINE and not ITEM.match(l) else "\n") + l
            before = len(l)

    i = 0
    while i < len(rows):
        l = rows[i]
        if l == NAME_RULE and rows[i + 2:i + 3] == [NAME_RULE]:
            flush()
            out.append(("title", " ".join(rows[i + 1].split())))
            i += 3
            continue
        if l.strip() == "" or MARK.sub("", l.strip()) in ("", "*") or RULE.match(l):
            flush()
        else:
            block.append(l)
        i += 1
    flush()
    return out


def _words(p: str) -> list[str]:
    return re.findall(r"[^\W_]+", p.lower().replace("https:", "http:"))


def _short(p: str) -> str:
    p = " ".join(p.split())
    return p if len(p) <= 60 else p[:57].rsplit(" ", 1)[0] + " …"


def once(texts: list[tuple[str, str]]) -> list[list]:
    """[제목, 글]들을 번호를 붙인 [제목, 문단들]로. 앞에 이미 나온 글은 몇 번과 같은지 한 줄로 적는다.
    문단을 나눈 자리는 알림마다 달라서, 문단이 아니라 이어지는 낱말로 견준다."""
    out: list[list] = []
    seq: list[str] = []              # 지금까지 둔 낱말. 묶음이나 가리킨 자리에서 끊기면 ""
    owner: list[int] = []            # 그 낱말이 있는 묶음의 번호
    at: dict[tuple, list[int]] = {}  # 이어진 낱말 GRAM개 → seq의 자리들

    def keep(words: list[str]) -> None:
        for w in words:
            seq.append(w)
            owner.append(len(out))
            if len(seq) >= GRAM:
                gram = tuple(seq[-GRAM:])
                if "" not in gram:
                    at.setdefault(gram, []).append(len(seq) - GRAM)

    for title, text in texts:
        part, items = "", []
        for kind, p in paragraphs(text) + [("title", "")]:
            if kind == "fine":
                items.append(p)
                continue
            if items:
                name = title + (" · " + part if part else "")
                out.append([f"{len(out) + 1}. {name}", []])
                _add(out[-1][1], items, seq, owner, at, keep)
                keep([""])
            part, items = p, []
    return out


def _add(body: list[str], items: list[str], seq: list[str], owner: list[int], at: dict, keep) -> None:
    """묶음 하나의 문단들을 넣는다. 앞과 이어서 같은 문단들은 한 줄이 된다."""
    words = [_words(p) for p in items]
    flat = [w for ws in words for w in ws]
    i = here = 0                      # here: 문단 i의 첫 낱말이 flat의 어디인지
    while i < len(items):
        best, where = 0, 0
        for s in at.get(tuple(flat[here:here + GRAM]), []):
            n = 0
            while here + n < len(flat) and s + n < len(seq) and seq[s + n] == flat[here + n]:
                n += 1
            if n > best:
                best, where = n, s
        count, left = 0, best         # 통째로 같은 문단이 몇 개인지
        while i + count < len(items) and len(words[i + count]) <= left:
            left -= len(words[i + count])
            count += 1
        if count and sum(map(len, items[i:i + count])) >= SAME:
            span = f'"{_short(items[i])}"' + (f' … "{_short(items[i + count - 1])}"' if count > 1 else "")
            body.append(f"[Same text as in {owner[where]}: {span}]")
            keep([""])
        else:
            body.append(items[i])
            keep(words[i])
            count = 1
        here += sum(map(len, words[i:i + count]))
        i += count


def notices(cache: Path, libs: list[str]) -> tuple[list[tuple[str, str]], list[str]]:
    """구글 라이브러리들이 담고 있는 알림: [제목, 글]들(Apache-2.0, 그다음은 짧은 것부터)과 그런 라이브러리들."""
    found: dict[str, list[tuple[str, str]]] = {}      # 글 → [(이름, 라이브러리)]
    holders = []
    for lib in libs:
        aar = _file(cache, lib, ".aar")
        if aar is None:
            continue
        with zipfile.ZipFile(aar) as z:
            if "third_party_licenses.txt" not in z.namelist():
                continue
            raw = z.read("third_party_licenses.txt")
            index = json.loads(z.read("third_party_licenses.json"))
        holders.append(lib)
        for name, span in index.items():
            text = raw[span["start"]:span["start"] + span["length"]].decode("utf-8", "replace").strip()
            text = text.replace("\ufffd", '"')   # 구글이 묶을 때 깨진 굽은 따옴표
            found.setdefault(text, []).append((name, lib.split(":")[1]))
    texts_of: dict[str, int] = {}
    for users in found.values():
        for name in {n for n, _ in users}:
            texts_of[name] = texts_of.get(name, 0) + 1
    apache = max((t for t in found if re.match(r"\s*Apache License\s+Version 2\.0", t)), key=lambda t: len(found[t]))
    out = []
    for text in sorted(found, key=lambda t: (t != apache, len(t), t)):   # 가장 많이 가리킬 글을 맨 앞에 둔다
        users = found[text]
        titles = []
        for name in sorted({n for n, _ in users}, key=str.lower):
            where = sorted({l for n, l in users if n == name})
            titles.append(name if texts_of[name] == 1 else f"{name} ({', '.join(where)})")   # 같은 이름에 글이 여럿이면 어디 것인지 적는다
        out.append((", ".join(titles), text))
    return out, holders


def build(aab: Path) -> dict:
    cache = _cache()
    libs = libraries(aab)
    texts, holders = notices(cache, libs)
    if not holders:
        raise SystemExit(f"광고 SDK의 알림을 찾지 못했다 ({cache})")
    names = " ".join(t for t, _ in texts)
    by: dict[str, list[str]] = {}
    for lib in libs:
        licenses = _pom_licenses(cache, lib)
        if not licenses:
            raise SystemExit(f"라이선스를 모르는 라이브러리: {lib}")
        kind = _license(licenses)
        if not kind.startswith(("Apache-2.0", "Android Software")):
            need = NOTICE_OF.get(lib.split(":")[0])
            if need is None or need not in names:
                raise SystemExit(f"라이선스 글을 따로 찾아야 하는 라이브러리: {lib} ({kind})")
            kind += f" ({need})"
        group, name, version = lib.split(":")
        by.setdefault(kind, []).append(f"{group}:{name} {version}")
    listed = [f"{kind}\n" + "\n".join(by[kind]) for kind in sorted(by)]
    return {"made_from": libs, "libraries": listed, "texts": once(texts)}


def inside(aab: Path) -> dict:
    """AAB에 든 알림. 없으면 {}."""
    with zipfile.ZipFile(aab) as z:
        hits = [n for n in z.namelist() if n.endswith("assets/licenses/" + OUT.name)]
        return json.loads(z.read(hits[0])) if hits else {}


def check(aab: Path) -> list[str]:
    """AAB에 든 알림이 그 AAB의 라이브러리와 다르면 다른 것들 (+ 알림에 없는 것, - 이제 안 쓰는 것)."""
    have = set(inside(aab).get("made_from", []))
    now = set(libraries(aab))
    return [f"+{l}" for l in sorted(now - have)] + [f"-{l}" for l in sorted(have - now)]


if __name__ == "__main__":
    args = [a for a in sys.argv[1:] if a != "--check"]
    if len(args) != 1:
        raise SystemExit(__doc__)
    if "--check" in sys.argv:
        diff = check(Path(args[0]))
        print("알림과 라이브러리가 맞다" if not diff else "알림을 다시 만들어야 한다: " + ", ".join(diff))
        raise SystemExit(1 if diff else 0)
    data = build(Path(args[0]))
    OUT.parent.mkdir(parents=True, exist_ok=True)
    OUT.write_text(json.dumps(data, ensure_ascii=False, indent=0, separators=(",", ":")) + "\n", encoding="utf-8", newline="\n")
    size = sum(len(p) for _, ps in data["texts"] for p in ps)
    print(f"{OUT.relative_to(ROOT)}: 라이브러리 {len(data['made_from'])}개, 알림 {len(data['texts'])}개, {size}자")
