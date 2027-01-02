"""새바라기 개인정보 처리방침·이용약관·문의 페이지를 웹에 올릴 HTML 로 만든다 (컨셉 세션 update08, 2026-11-28. TT Wizard의 scripts/legal_pages.py 를 옮겨 왔다).

원문은 docs/legal/privacy.md·terms.md·support.md.
나오는 곳: web/privacy/index.html(https://archi142857.github.io/nearwings/privacy/), web/terms/index.html(…/terms/),
web/support/index.html(…/support/). 첫 화면 web/index.html 은 손으로 쓴 파일이다.
영어 쪽은 번역 docs/legal/<이름>-en.md 로 web/en/<이름>/index.html(…/en/privacy/ 등)을 만든다. 앱의 설정 화면이 영어일 때 연다.
이전 판은 docs/legal/<이름>-<시행일>.md 로 web/<이름>/<시행일>/index.html 을 만든다(처리방침 제17조 '이전 방침도 열람할 수 있도록 공개합니다').
Play Console의 개인정보처리방침 칸과 스토어 연락처가 이 주소를 쓴다. 앱 묶음에는 넣지 않는다.
.github/workflows/pages.yml 이 main 에 푸시할 때 --check 로 원문과 같은지 본 뒤 web/ 를 GitHub Pages 로 올린다.

원문에 쓰는 것은 문안에 나오는 만큼만 읽는다: ### 제목(h1), #### 제목(h2), 문단, 글머리표 목록(두 칸 들여 쓰면 안쪽 목록),
**굵게**(이용약관의 중요한 조항: 약관법 제3조), 번호 목록(1. , 줄 머리에서만).
글 속 주소(https://…)·메일 주소·기관 누리집(아래 SITES)은 링크로, 개발자 메일은 제목 '새바라기 문의'를 채운다.
【올리는 날】은 처음 시행일 EFFECTIVE, 【이 판 시행일】은 지금 판의 시행일 REVISED(이용약관은 TERMS_REVISED)로, 【이 판 시행일 전날】은 그 하루 앞으로 채운다.
【앱에 들어간 뒤에 넣음】이 붙은 줄과 【앱에 들어간 뒤에 넣음: …】 문장은 그 기능이 앱에 들어간 판에서만 넣는다(LATER_FEATURES: 글에 든 낱말로 기능을 찾는다).
영어 번역은 첫 #### 부터 줄의 짜임(제목, 문단, 목록)이 한국어 원문과 같아야 한다. 한쪽만 고치면 멈춘다(check_pair).

    python3 tools/legal_pages.py          # 다시 만든다
    python3 tools/legal_pages.py --check  # 원문과 같은지 본다(다르면 1)
"""
from __future__ import annotations

import argparse
import html
import re
import sys
from datetime import date, timedelta
from pathlib import Path
from urllib.parse import quote

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "docs" / "legal"
WEB = ROOT / "web"

# 처음 시행일(처음 올린 날, 처리방침 제17조 '최초 시행')
EFFECTIVE = "2026년 11월 28일"
# 지금 판의 시행일(맨 위 시행일). 처리방침을 바꾸면 시행일 7일 전에 알리고(제17조), 지금 판을 이전 판으로 남긴다(TT Wizard와 같다)
# 알리는 법: 새 글을 시행일과 함께 먼저 올린다. 시행일 전날까지는 이전 판이 적용된다고 글 위에 적혀 있다.
# 0.2.0 판(사진 저장과 보내기, 진동)은 2026년 12월 25일에, 관찰 일지를 더한 처리방침은 2027년 1월 2일에 올렸다. 다음에 바꿀 때 아래 두 날짜를 올리는 날 + 7일로 고친다.
# 다른 사람이 그 판을 받는 것(Play 내부 테스트 포함)은 시행일부터 한다
REVISED = "2027년 1월 9일"
TERMS_REVISED = "2027년 1월 1일"  # 이용약관의 시행일(원문의 【이 판 시행일】)
# 위치(대략 위치로 지역 고르기)가 앱에 들어간 판(1단계)에서 True. 켜면 처리방침 제1조·제13조의 위치 줄이 들어간다
LOCATION_IN_APP = False
# 【앱에 들어간 뒤에 넣음】이 붙은 줄·문장이 어느 기능인지: 그 글에 든 낱말 → 켜는 이름(위). 낱말이 없거나 둘 이상이면 멈춘다
LATER_FEATURES = {"위치": "LOCATION_IN_APP", "location": "LOCATION_IN_APP"}  # 영어 번역은 영어 낱말로 찾는다
LATER_MARKERS: dict[str, str] = {}  # 표시가 곧 조건인 줄(TT Wizard의 Tachyon 같은 것). 지금은 없다
DEV_MAIL = "sanger.lee138@gmail.com"
MAIL_SUBJECT = "새바라기 문의"
MAIL_SUBJECTS: dict[str, str] = {}  # 글 덩이에 이 말이 있으면 그 덩이의 개발자 메일 링크는 이 제목
SITES = ("privacy.kisa.or.kr", "www.kopico.go.kr", "www.spo.go.kr", "ecrm.police.go.kr")  # 처리방침 제16조 기관(글에는 https:// 없이)

PAGES = {  # 원문 → (나오는 폴더, 문서 제목(원문의 ### 제목은 이것이거나 '새바라기 ' + 이것), 설명, 맞은편 페이지)
    "privacy": ("privacy", "개인정보 처리방침", "새바라기가 처리하는 개인정보와 열람, 삭제를 요청하는 방법", ("terms", "이용약관")),
    "terms": ("terms", "이용약관", "새바라기 이용약관", ("privacy", "개인정보 처리방침")),
    "support": ("support", "문의", "새바라기 오류 제보, 새 정보 고치기와 문의", ("privacy", "개인정보 처리방침")),
    # 영어 번역(-en)
    "privacy-en": ("en/privacy", "Privacy Policy", "How NearWings handles personal information, and how to see or delete it", ("en/terms", "Terms of Use")),
    "terms-en": ("en/terms", "Terms of Use", "Terms of use for NearWings", ("en/privacy", "Privacy Policy")),
    "support-en": ("en/support", "Contact", "Report a problem, correct bird information or ask about NearWings", ("en/privacy", "Privacy Policy")),
    # 이전 판: 올렸던 글을 【】 를 푼 채로 두고 고치지 않는다. 맞은편은 지금 판
    "privacy-2026-11-28": ("privacy/2026-11-28", "개인정보 처리방침", "새바라기 이전 개인정보 처리방침(2026년 11월 28일 시행)", ("privacy", "최신 개인정보 처리방침")),
    "privacy-2027-01-01": ("privacy/2027-01-01", "개인정보 처리방침", "새바라기 이전 개인정보 처리방침(2027년 1월 1일 시행)", ("privacy", "최신 개인정보 처리방침")),
    "terms-2026-11-28": ("terms/2026-11-28", "이용약관", "새바라기 이전 이용약관(2026년 11월 28일 시행)", ("terms", "최신 이용약관")),
}

# 쪽의 말. logo: 로딩 화면의 이름 글자(art/splash/name_*_1x.png)를 4배로 키운 그림과 그 크기, date: 날짜 줄의 첫말, mail: 메일 제목
WORDS = {
    "ko": {"name": "새바라기", "logo": ("name-ko.png", 184, 44), "date": "시행일:", "mail": MAIL_SUBJECT, "nav": "다른 페이지", "support": ("support", "문의")},
    "en": {"name": "NearWings", "logo": ("name-en.png", 268, 52), "date": "Effective date:", "mail": "NearWings", "nav": "Other pages", "support": ("en/support", "Contact")},
}
MONTHS = ("January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December")

LATER = "【앱에 들어간 뒤에 넣음】"
LATER_INLINE = re.compile(r"\s*【앱에 들어간 뒤에 넣음:\s*(.*?)】")
# 주소·메일은 ASCII 글자만(바로 뒤에 붙은 한글 조사 '으로' 같은 것을 먹지 않게), 주소 끝의 마침표·쉼표는 글의 것이다
LINK = re.compile(r"https?://[!-'*-~]*[!-'*+\-/-~]|[A-Za-z0-9._%+-]+@[A-Za-z0-9-]+(?:\.[A-Za-z0-9-]+)+|" + "|".join(re.escape(s) for s in SITES))


# 모양: 게임과 같은 종이색 바탕(#EFE6D2)과 도감 쪽 종이(#F6F1E3), 이름 글자 색(#2E2922). 머리는 로딩 화면의 이름 글자(1칸 = 1화소)를 4배로.
# 밝은 화면만 쓴다(게임에도 어두운 화면 설정이 없다). 바깥 글꼴은 받지 않는다(처리방침 제12조: 웹은 GitHub 말고 접속하는 곳이 없다)
STYLE = """
:root { color-scheme: light; --bg: #efe6d2; --card: #f6f1e3; --heading: #2e2922; --text: #2e2922; --text2: #4a4339; --text3: #6b6255;
  --line-strong: #8a7f6e; --focus: #c25440; }
html { background: var(--bg); -webkit-text-size-adjust: 100%; text-size-adjust: 100%; }
body { margin: 0; background: var(--bg); color: var(--text2); font: 400 1rem/1.6rem -apple-system, BlinkMacSystemFont, "Apple SD Gothic Neo",
  "Noto Sans KR", "Malgun Gothic", sans-serif; word-break: keep-all; overflow-wrap: break-word; }
.page { box-sizing: border-box; max-width: 44rem; margin: 0 auto; padding: 16px 20px 48px; }
.top { display: flex; align-items: center; min-height: 64px; margin-bottom: 4px; }
.top a { display: inline-flex; align-items: center; min-height: 48px; }
.top img { display: block; image-rendering: pixelated; }
main { padding: 24px 20px 32px; border-radius: 8px; background: var(--card); }
h1 { margin: 0 0 4px; color: var(--heading); font-size: 1.25rem; line-height: 1.75rem; font-weight: 700; }
h2 { margin: 32px 0 8px; color: var(--heading); font-size: 1.0625rem; line-height: 1.5rem; font-weight: 700; }
p { margin: 0 0 12px; }
.date { margin-bottom: 24px; color: var(--text3); font-size: .875rem; line-height: 1.25rem; }
ul, ol { margin: 0 0 12px; padding-left: 1.25rem; }
ul ul { margin: 4px 0 0; }
li { margin: 0 0 6px; }
a { color: var(--text); text-decoration: underline; text-decoration-color: var(--line-strong); text-underline-offset: 3px; overflow-wrap: anywhere; }
a:focus-visible { outline: 2px solid var(--focus); outline-offset: 2px; border-radius: 2px; }
.bottom { display: flex; flex-wrap: wrap; gap: 8px 16px; margin-top: 16px; padding: 0 4px; color: var(--text3); font-size: .875rem; line-height: 1.25rem; }
.bottom a { display: inline-flex; align-items: center; min-height: 48px; color: var(--text3); }
@media (min-width: 37.5em) { .page { padding-top: 24px; } main { padding: 32px 32px 40px; } }
"""



def later_on(text: str) -> bool:
    """【앱에 들어간 뒤에 넣음】이 붙은 글의 기능이 앱에 들어갔는지(그 글에 든 LATER_FEATURES 낱말로 찾는다)"""
    hits = [flag for word, flag in LATER_FEATURES.items() if word in text]
    if len(hits) != 1:
        raise SystemExit(f"【앱에 들어간 뒤에 넣음】이 어느 기능인지 모르겠다(LATER_FEATURES 에 낱말을 더한다): {text[:60]!r}")
    return bool(globals()[hits[0]])


def lang_of(name: str) -> str:
    return "en" if name.endswith("-en") else "ko"


def date_in(day: str, lang: str, before: int = 0) -> str:
    """'2027년 1월 7일' → 한국어 쪽은 그대로, 영어 쪽은 '7 January 2027'. before: 그날보다 며칠 앞"""
    t = date(*map(int, re.findall(r"\d+", day))) - timedelta(days=before)
    return f"{t.day} {MONTHS[t.month - 1]} {t.year}" if lang == "en" else f"{t.year}년 {t.month}월 {t.day}일"


def resolve(text: str, name: str = "privacy") -> str:
    """【】 자리를 판에 맞게 푼다. 시행일은 이용약관이면(이전 판도) TERMS_REVISED, 나머지는 REVISED"""
    revised, lang = TERMS_REVISED if name.split("-")[0] == "terms" else REVISED, lang_of(name)
    text = text.replace("【올리는 날】", date_in(EFFECTIVE, lang)).replace("【이 판 시행일】", date_in(revised, lang))
    text = text.replace("【이 판 시행일 전날】", date_in(revised, lang, 1))
    text = LATER_INLINE.sub(lambda m: " " + m.group(1) if later_on(m.group(1)) else "", text)
    lines = []
    for line in text.split("\n"):
        if LATER in line:
            if not later_on(line):
                continue
            line = line.replace(" " + LATER, "").replace(LATER, "")
        marks = [m for m in LATER_MARKERS if m in line]
        if marks:
            if not all(globals()[LATER_MARKERS[m]] for m in marks):
                continue
            for m in marks:
                line = line.replace(" " + m, "").replace(m, "")
        lines.append(line)
    return "\n".join(lines)


BOLD = re.compile(r"\*\*(.+?)\*\*")  # **굵게**: 약관의 중요한 조항(약관법 제3조 '알아보기 쉽게', 법무 11/23, update147)


def inline(text: str, mail: str = MAIL_SUBJECT) -> str:
    """글 한 덩이 → HTML(**…** 는 굵게, 링크 넣기). 개발자 메일은 제목을 채운다(그 덩이에 MAIL_SUBJECTS 의 말이 있으면 그 제목, 없으면 mail)"""
    subject = next((s for word, s in MAIL_SUBJECTS.items() if word in text), mail)
    out, last = [], 0
    for m in BOLD.finditer(text):
        out.append(links(text[last:m.start()], subject))
        out.append(f"<strong>{links(m.group(1), subject)}</strong>")
        last = m.end()
    out.append(links(text[last:], subject))
    return "".join(out)


def links(text: str, subject: str) -> str:
    """글 조각 → HTML(글 속 주소·메일·기관 누리집을 링크로)"""
    out, last = [], 0
    for m in LINK.finditer(text):
        out.append(html.escape(text[last:m.start()], quote=False))
        s = m.group(0)
        if "@" in s and not s.startswith("http"):
            href = f"mailto:{s}" + (f"?subject={quote(subject)}" if s == DEV_MAIL else "")
        elif s.startswith("http"):
            href = s
        else:
            href = f"https://{s}"
        out.append(f'<a href="{html.escape(href)}">{html.escape(s, quote=False)}</a>')
        last = m.end()
    out.append(html.escape(text[last:], quote=False))
    return "".join(out)


def source(name: str) -> str:
    """원문에서 주석을 빼고 【】 를 푼 글"""
    return resolve(re.sub(r"<!--.*?-->", "", (SRC / f"{name}.md").read_text(encoding="utf-8"), flags=re.S).strip("\n"), name)


def body(name: str) -> tuple[str, str]:
    """원문 → (h1 글, 본문 HTML). h1 바로 아래 '시행일: …' 문단은 날짜 줄로. 줄 머리의 '1. ' 꼴은 번호 목록(ol)"""
    w = WORDS[lang_of(name)]
    title, parts, para, stack = "", [], [], []  # stack: 열린 목록의 들여쓰기 깊이
    numbered = []  # 열린 번호 목록(하나, 줄 머리에서만)

    def close_para():
        if para:
            text = " ".join(para)
            cls = ' class="date"' if text.startswith(w["date"]) and not any(p.startswith("<h2") for p in parts) else ""
            parts.append(f"<p{cls}>{inline(text, w['mail'])}</p>")
            para.clear()

    def close_lists(depth: int = -1):
        while stack and stack[-1] > depth:
            stack.pop()
            parts.append("</li></ul>")

    def close_numbered():
        if numbered:
            numbered.clear()
            parts.append("</li></ol>")

    for line in source(name).split("\n"):
        if not line.strip():
            close_para()
            continue
        n = re.match(r"^(\d+)\. (.*)$", line)
        if n and not stack:
            close_para()
            if numbered:
                parts.append("</li>")
            else:
                parts.append("<ol>")
                numbered.append(True)
            parts.append(f"<li>{inline(n.group(2).strip(), w['mail'])}")
            continue
        close_numbered()
        m = re.match(r"^( *)- (.*)$", line)
        if m:
            close_para()
            depth = len(m.group(1)) // 2
            if stack and stack[-1] == depth:
                parts.append("</li>")
            elif stack and stack[-1] > depth:
                close_lists(depth)
                parts.append("</li>")
            if not stack or stack[-1] < depth:
                parts.append("<ul>")
                stack.append(depth)
            parts.append(f"<li>{inline(m.group(2).strip(), w['mail'])}")
            continue
        close_lists()
        if line.startswith("#### "):
            close_para()
            parts.append(f"<h2>{inline(line[5:].strip(), w['mail'])}</h2>")
        elif line.startswith("### "):
            close_para()
            title = line[4:].strip()
        else:
            para.append(line.strip())
    close_para()
    close_lists()
    close_numbered()
    return title, "\n".join(parts)


def shape(name: str) -> list[tuple[str, str]]:
    """원문의 짜임: 첫 #### 부터 줄마다 (꼴, 그 줄이 든 제목). 꼴은 제목, 문단, 번호, 목록의 깊이"""
    out, where = [], ""
    for line in source(name).split("\n"):
        if line.startswith("#### "):
            where = line[5:]
        if not where or not line.strip():
            continue
        m = re.match(r"^( *- |\d+\. |#### )", line)
        out.append((re.sub(r"\d+", "1", m.group(1)) if m else "", where))
    return out


def check_pair(name: str) -> None:
    """한국어 원문과 영어 번역이 같은 자리에 같은 것을 적었는지 본다. 한쪽에만 줄이 있으면 멈춘다"""
    ko, en = shape(name), shape(f"{name}-en")
    for a, b in zip(ko + [("끝", "끝")], en + [("끝", "끝")]):
        if a[0] != b[0]:
            raise SystemExit(f"{name}.md 와 {name}-en.md 의 짜임이 다르다: '{a[1]}' 과 '{b[1]}' 을 맞춰 본다")


def page(name: str) -> str:
    folder, title, description, (other, other_title) = PAGES[name]
    lang = lang_of(name)
    w = WORDS[lang]
    up = "../" * (folder.count("/") + 1)  # 첫 화면(…/nearwings/)까지
    logo, logo_w, logo_h = w["logo"]
    support, support_title = w["support"]
    switch = ""  # 다른 언어의 같은 쪽(이전 판에는 없다)
    if f"{name}-en" in PAGES:
        switch = f'<a href="{up}{PAGES[f"{name}-en"][0]}/" lang="en" hreflang="en">English</a>'
    elif lang == "en":
        switch = f'<a href="{up}{PAGES[name[:-3]][0]}/" lang="ko" hreflang="ko">한국어</a>'
    h1, content = body(name)
    if h1 not in (title, f"{w['name']} {title}"):
        raise SystemExit(f"{name}.md: 맨 위 제목이 '{title}' 이 아니다: {h1!r}")
    if "【" in content or "】" in content:
        raise SystemExit(f"{name}.md: 풀지 않은 【】 가 있다")
    return f"""<!doctype html>
<!-- tools/legal_pages.py 가 docs/legal/{name}.md 로 만든 파일이다. 여기를 고치지 말고 원문을 고친 뒤 다시 만든다 -->
<html lang="{lang}">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<meta name="color-scheme" content="light">
<title>{html.escape(title)} · {w["name"]}</title>
<meta name="description" content="{html.escape(description)}">
<link rel="icon" href="{up}icons/icon-128.png" sizes="128x128" type="image/png">
<style>{STYLE}</style>
</head>
<body>
<div class="page">
<header class="top"><a href="{up}"><img src="{up}icons/{logo}" alt="{w["name"]}" width="{logo_w}" height="{logo_h}"></a></header>
<main>
<h1>{html.escape(h1)}</h1>
{content}
</main>
<nav class="bottom" aria-label="{w["nav"]}"><a href="{up}{other}/">{html.escape(other_title)}</a><a href="{up}{support}/">{support_title}</a><a href="{up}">{w["name"]}</a>{switch}</nav>
</div>
</body>
</html>
"""


def main(argv: list[str] | None = None) -> int:
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--check", action="store_true", help="만든 파일이 원문과 같은지만 본다")
    args = ap.parse_args(argv)
    for name in PAGES:
        if f"{name}-en" in PAGES:
            check_pair(name)
    stale = []
    for name, (folder, *_rest) in PAGES.items():
        out = WEB / folder / "index.html"
        text = page(name)
        if args.check:
            if not out.exists() or out.read_text(encoding="utf-8") != text:
                stale.append(str(out.relative_to(ROOT)))
            continue
        out.parent.mkdir(parents=True, exist_ok=True)
        out.write_text(text, encoding="utf-8", newline="\n")
        print(f"  {out.relative_to(ROOT)}")
    if stale:
        print("원문과 다르다(python3 tools/legal_pages.py 로 다시 만든다): " + ", ".join(stale), file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
