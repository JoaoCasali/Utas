#!/usr/bin/env python3
import datetime
import glob
import json
import os
import re
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor

# --- Configuração -----------------------------------------------------------
# Esta é uma skill de exemplo. Os valores <ENTRE_SINAIS> são placeholders que a
# IA preenche com o usuário no primeiro uso (veja "Primeiro uso" no SKILL.md).
# Enquanto houver placeholder, a conferência dos cards não roda: o painel de
# cards sai só com um aviso para configurar.

# True para conferir os cards de um board do GitHub Projects; False para desligar.
CARDS_ENABLED = "<SIM_OU_NAO>"
# Título do painel de cards. Ex.: "Cards do time".
BOARD_TITLE = "<TITULO_DO_BLOCO>"
# Dono (org ou usuário) do board e dos repositórios. Ex.: "minha-org".
ORG = "<ORG_DO_GITHUB>"
# Número do board no GitHub Projects (o N de github.com/orgs/<org>/projects/N).
BOARD = "<NUMERO_DO_BOARD>"
# Repositórios onde procurar branches que ainda não têm PR.
REPOS = ["<REPO_1>", "<REPO_2>"]
# Nomes exatos das colunas (campo Status) do board.
COL_DEV = "<COLUNA_EM_DESENVOLVIMENTO>"
COL_REVIEW = "<COLUNA_EM_REVISAO>"
COL_DONE = "<COLUNA_ENTREGUE>"
# Opcional: pasta com as specs (<slug>/pitch.md) que citam o card pelo link da issue.
# Complementa as PRs que citam a issue no GitHub. Sem specs, deixe "".
SPECS_DIR = "<PASTA_DAS_SPECS>"
# -----------------------------------------------------------------------------

PREFIXES = ("feat", "fix", "chore")
BRANCH_MENTION = re.compile(r"`((?:feat|fix|chore)/[A-Za-z0-9._/-]+)`")


def _placeholder(value):
    return isinstance(value, str) and value.startswith("<") and value.endswith(">")


def pending_config():
    """Nomes das configurações que ainda têm placeholder."""
    if _placeholder(CARDS_ENABLED):
        return ["CARDS_ENABLED"]
    if CARDS_ENABLED is False:
        return []
    values = {"BOARD_TITLE": BOARD_TITLE, "ORG": ORG, "BOARD": BOARD, "COL_DEV": COL_DEV,
              "COL_REVIEW": COL_REVIEW, "COL_DONE": COL_DONE, "SPECS_DIR": SPECS_DIR}
    pending = [name for name, value in values.items() if _placeholder(value)]
    if not REPOS or any(_placeholder(r) for r in REPOS):
        pending.append("REPOS")
    return pending


class NotConfigured(RuntimeError):
    pass


def gh(*args, check=True):
    r = subprocess.run(["gh", *args], check=False, capture_output=True, text=True, encoding="utf-8")
    if r.returncode != 0:
        if check:
            raise RuntimeError(r.stderr.strip())
        return None
    return r.stdout


def my_login():
    return gh("api", "user", "-q", ".login").strip()


def board_cards(login):
    items = json.loads(gh("project", "item-list", str(BOARD), "--owner", ORG, "--limit", "500", "--format", "json"))["items"]
    cards = []
    for it in items:
        content = it.get("content") or {}
        if content.get("type") != "Issue":
            continue
        if login not in (it.get("assignees") or []):
            continue
        if it.get("status") not in (COL_DEV, COL_REVIEW):
            continue
        cards.append({
            "repo": content["repository"].split("/")[-1],
            "number": content["number"],
            "title": content["title"].strip(),
            "url": content["url"],
            "status": it["status"],
        })
    return cards


ISSUE_PRS_QUERY = """query($o:String!,$r:String!,$n:Int!){repository(owner:$o,name:$r){issue(number:$n){
assignees(first:20){nodes{login}}
closedByPullRequestsReferences(first:50,includeClosedPrs:true){nodes{...pr}}
timelineItems(last:100,itemTypes:[CROSS_REFERENCED_EVENT]){nodes{... on CrossReferencedEvent{source{...pr}}}}}}}
fragment pr on PullRequest{number title url state isDraft headRefName author{login} repository{name owner{login}}}"""


def issue_prs(card):
    """PRs ligadas à issue do card no GitHub: as vinculadas e as que a citam.
    Das que só citam, valem as de quem é responsável pelo card; as outras podem
    ser menção de passagem."""
    owner, repo = card["url"].split("github.com/")[1].split("/")[:2]
    out = gh("api", "graphql", "-f", f"query={ISSUE_PRS_QUERY}", "-F", f"o={owner}", "-F", f"r={repo}",
             "-F", f"n={card['number']}")
    issue = json.loads(out)["data"]["repository"]["issue"]
    people = {a["login"] for a in issue["assignees"]["nodes"]}
    cited = [n["source"] for n in issue["timelineItems"]["nodes"] if n.get("source")]
    cited = [p for p in cited if (p.get("author") or {}).get("login") in people]
    prs = []
    for p in issue["closedByPullRequestsReferences"]["nodes"] + cited:
        if p["repository"]["owner"]["login"].lower() != ORG.lower():
            continue
        state = p["state"].lower()
        if state == "open":
            state = "draft" if p["isDraft"] else "ready"
        prs.append({"repo": p["repository"]["name"], "number": p["number"], "title": p["title"], "url": p["url"],
                    "state": state, "branch": p["headRefName"]})
    return prs


def pitch_index():
    index = {}
    if not SPECS_DIR:
        return index
    issue_link = re.compile(rf"github\.com/{re.escape(ORG)}/([\w.-]+)/issues/(\d+)")
    for path in glob.glob(os.path.join(os.path.expanduser(SPECS_DIR), "*", "pitch.md")):
        with open(path, encoding="utf-8") as f:
            head = "".join(f.readline() for _ in range(12))
        m = issue_link.search(head)
        if m:
            index.setdefault((m.group(1), int(m.group(2))), os.path.basename(os.path.dirname(path)))
    return index


def candidate_branches(slug):
    names = {f"{p}/{slug}" for p in PREFIXES}
    for path in glob.glob(os.path.join(os.path.expanduser(SPECS_DIR), slug, "*.md")):
        with open(path, encoding="utf-8") as f:
            names.update(BRANCH_MENTION.findall(f.read()))
    return sorted(names)


def find_prs(branch):
    out = gh("search", "prs", "--owner", ORG, f"head:{branch}", "--json", "number,repository,state,isDraft,title,url", check=False)
    prs = []
    for p in json.loads(out or "[]"):
        state = "draft" if p["state"] == "open" and p["isDraft"] else "ready" if p["state"] == "open" else None
        if state is None:
            detail = gh("pr", "view", str(p["number"]), "-R", p["repository"]["nameWithOwner"], "--json", "mergedAt", check=False)
            merged = bool(detail and json.loads(detail).get("mergedAt"))
            state = "merged" if merged else "closed"
        prs.append({"repo": p["repository"]["name"], "number": p["number"], "title": p["title"], "url": p["url"], "state": state, "branch": branch})
    return prs


def branch_exists(repo, branch):
    return gh("api", f"repos/{ORG}/{repo}/branches/{branch}", "-q", ".name", check=False) is not None


def find_branches(branches):
    pairs = [(r, b) for r in REPOS for b in branches]
    with ThreadPoolExecutor(8) as pool:
        hits = list(pool.map(lambda rb: branch_exists(*rb), pairs))
    return [f"{r}:{b}" for (r, b), hit in zip(pairs, hits) if hit]


def evaluate(card, prs, branches):
    open_prs = [p for p in prs if p["state"] in ("draft", "ready")]
    merged = [p for p in prs if p["state"] == "merged"]
    states = {p["state"] for p in open_prs}
    if len(states) > 1:
        return "error", None, "PRs em estados diferentes: " + ", ".join(f"{p['repo']}#{p['number']} {p['state']}" for p in open_prs)
    if open_prs:
        expected = COL_REVIEW if states == {"ready"} else COL_DEV
        if card["status"] == expected:
            return "ok", expected, ""
        reason = "todas as PRs estão prontas" if expected == COL_REVIEW else "há PR em rascunho"
        return "error", expected, f"{reason}; o card devia estar em {expected}"
    if merged:
        return "weak", COL_DONE, f"PRs já mergeadas; o card devia ir para {COL_DONE}"
    if prs:
        return "weak", None, "só há PR fechada sem merge"
    if branches:
        if card["status"] == COL_DEV:
            return "ok", COL_DEV, ""
        return "error", COL_DEV, f"há branch mas nenhuma PR; o card devia estar em {COL_DEV}"
    if card["status"] == COL_REVIEW:
        return "error", COL_DEV, f"sem PR para revisar; o card devia estar em {COL_DEV}"
    return "weak", None, "sem branch nem PR no GitHub (pode estar só local)"


def inspect(card, index):
    slug = index.get((card["repo"], card["number"]))

    def weak(reason):
        return {**card, "slug": slug, "prs": [], "branches": [], "level": "weak", "expected": None, "reason": reason}

    try:
        prs = issue_prs(card)
    except RuntimeError as ex:
        return weak(f"não consegui ler as PRs do card: {str(ex)[:200]}")
    if not prs and not slug:
        return weak("nenhuma PR cita este card no GitHub")
    branches = candidate_branches(slug) if slug else []
    if branches:
        with ThreadPoolExecutor(6) as pool:
            prs += [p for found in pool.map(find_prs, branches) for p in found]
    unique = {(p["repo"], p["number"]): p for p in prs}
    prs = sorted(unique.values(), key=lambda p: (p["repo"], p["number"]))
    existing = [] if prs else find_branches(branches)
    level, expected, reason = evaluate(card, prs, existing)
    return {**card, "slug": slug, "prs": prs, "branches": existing, "level": level, "expected": expected, "reason": reason}


def scan_cards():
    pending = pending_config()
    if pending:
        raise NotConfigured("skill não configurada: preencha " + ", ".join(pending)
                            + " em scripts/cards.py (veja Primeiro uso no SKILL.md)")
    cards = board_cards(my_login())
    index = pitch_index()
    with ThreadPoolExecutor(4) as pool:
        return list(pool.map(lambda c: inspect(c, index), cards))


# --- Montagem do painel (funções puras: dados dos cards -> dicionário do painel) ---

def column(title, level, items):
    """Coluna do kanban; vazia, continua na tela com um aviso."""
    block = {"title": title, "level": level}
    if items:
        block["sections"] = [{"level": level, "items": [card_item(c) for c in items]}]
    else:
        block["message"] = "Nenhum card."
    return block


def card_item(c):
    overline = c["status"]
    if c["expected"] and c["expected"] != c["status"]:
        overline += f" → devia estar em {c['expected']}"
    details = [{"text": f"{p['repo']} #{p['number']} — {p['state']}", "url": p["url"]} for p in c["prs"]]
    details += [{"text": f"branch {b}"} for b in c["branches"]]
    return {
        "overline": overline,
        "title": f"{c['title']} (#{c['number']})",
        "url": c["url"],
        "level": "warning" if c["level"] == "weak" else c["level"],
        "note": c["reason"],
        "details": details,
    }


def cards_blocks(cards):
    """Colunas do kanban, pela situação de cada card."""
    return [column(title, level, [c for c in cards if c["level"] == key]) for title, level, key in (
        ("Coluna errada", "error", "error"),
        ("Para conferir", "warning", "weak"),
        ("Coluna certa", "ok", "ok"),
    )]


def build_painel(cards, error, now):
    pending = pending_config()
    painel = {
        "kind": "painel",
        "title": "Cards" if pending else BOARD_TITLE,
        "subtitle": f"{now:%d/%m/%Y %H:%M}" + ("" if pending else f" · {COL_DEV} e {COL_REVIEW}"),
    }
    if error:
        painel["blocks"] = [{"message": f"Não consegui validar os cards: {error[:200]}"}]
    elif not cards:
        painel["blocks"] = [{"message": "Nenhum card seu nessas colunas."}]
    else:
        painel["layout"] = "kanban"
        painel["blocks"] = cards_blocks(cards)
    return painel


def load_cards():
    """(cards, erro): a conferência dos cards nunca levanta exceção.
    (None, None) quando ela está desligada (CARDS_ENABLED = False)."""
    if CARDS_ENABLED is False:
        return None, None
    try:
        return scan_cards(), None
    except Exception as ex:  # noqa: BLE001 - qualquer falha dos cards vira mensagem no painel
        return [], str(ex)


def write_painel(path, now=None):
    """Grava o painel de cards inteiro em `path`. Com os cards desligados, não grava e
    apaga o arquivo se ele existir. Devolve True se gravou."""
    cards, error = load_cards()
    if cards is None and error is None:
        if os.path.lexists(path):
            os.remove(path)
        return False
    painel = build_painel(cards, error, now or datetime.datetime.now())
    os.makedirs(os.path.dirname(os.path.abspath(path)), exist_ok=True)
    with open(path, "w", encoding="utf-8") as f:
        json.dump(painel, f, ensure_ascii=False, indent=2)
    return True


def main(argv):
    if "--check" in argv:
        # Usado no primeiro uso: lista o que falta configurar (código 3) ou diz que está pronto.
        missing = pending_config()
        if missing:
            print("PENDENTE: " + ", ".join(missing))
            return 3
        print("CONFIGURADA" if CARDS_ENABLED else "CONFIGURADA (cards desligados)")
        return 0
    if "--write" in argv:
        i = argv.index("--write")
        if i + 1 >= len(argv):
            print("Uso: cards.py --write <painel.json>", file=sys.stderr)
            return 64
        path = argv[i + 1]
        print(path if write_painel(path) else "Cards desligados: nada gravado.")
        return 0
    json.dump(scan_cards(), sys.stdout, ensure_ascii=False, indent=2)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
