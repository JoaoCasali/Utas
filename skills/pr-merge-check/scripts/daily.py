#!/usr/bin/env python3
import datetime
import html
import json
import os
import shlex
import shutil
import subprocess
import sys
import urllib.parse

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import cards as board
from scan import scan

OUT_DIR = os.path.expanduser("~/.claude/pr-merge-check-reports")
KEEP_DAYS = 10

LABELS = {
    "draft": "em draft",
    "conflict": "conflito com a base",
    "behind": "branch desatualizada",
    "ci_failed": "CI falhando",
    "changes_requested": "changes requested",
    "unresolved_comments": "comentários não resolvidos",
}

def reasons(pr):
    out = []
    for b in pr["blockers"]:
        if b == "unresolved_comments":
            out.append(f"{pr['unresolved_threads']} thread(s) aberta(s)")
        elif b == "ci_failed":
            out.append("CI falhando: " + ", ".join(pr["failed_checks"]))
        else:
            out.append(LABELS[b])
    return out

# --- Montagem do painel (funções puras: dados do scan e dos cards -> dicionário do painel) ---

def pr_item(pr, with_reasons):
    return {
        "overline": pr["repo"].split("/")[1],
        "title": f"{pr['title']} (#{pr['number']})",
        "subtitle": f"{pr['branch']} → {pr['base']}",
        "url": pr["url"],
        "tags": reasons(pr) if with_reasons else [],
    }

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

def section(title, level, items, build):
    if not items:
        return None
    return {"title": title, "level": level, "items": [build(i) for i in items]}

def prs_block(prs):
    block = {"title": "PRs abertas"}
    if not prs:
        block["message"] = "Nenhuma PR aberta."
        return block
    blocked = [p for p in prs if p["blockers"]]
    ready = [p for p in prs if not p["blockers"] and not p["awaiting_review"]]
    waiting = [p for p in prs if not p["blockers"] and p["awaiting_review"]]
    sections = [
        section("Com impeditivo", "error", blocked, lambda p: pr_item(p, True)),
        section("Prontas para merge", "ok", ready, lambda p: pr_item(p, False)),
        section("Aguardando review", "neutral", waiting, lambda p: pr_item(p, False)),
    ]
    block["sections"] = [s for s in sections if s]
    return block

def cards_block(cards, error):
    block = {"title": "Cards", "subtitle": None}
    if not board.pending_config():
        block = {"title": board.BOARD_TITLE, "subtitle": f"{board.COL_DEV} e {board.COL_REVIEW}"}
    if error:
        block["message"] = f"Não consegui validar os cards: {error[:200]}"
        return block
    sections = [
        section("Coluna errada", "error", [c for c in cards if c["level"] == "error"], card_item),
        section("Para conferir", "warning", [c for c in cards if c["level"] == "weak"], card_item),
        section("Coluna certa", "ok", [c for c in cards if c["level"] == "ok"], card_item),
    ]
    sections = [s for s in sections if s]
    if sections:
        block["sections"] = sections
    else:
        block["message"] = "Nenhum card seu nessas colunas."
    return block

def build_painel(prs, cards, cards_error, now):
    return {
        "kind": "painel",
        "title": "PRs abertas",
        "subtitle": f"{now:%d/%m/%Y %H:%M}",
        # cards None e sem erro: conferência dos cards desligada (CARDS_ENABLED = False).
        "blocks": [prs_block(prs)] + ([] if cards is None and not cards_error else [cards_block(cards or [], cards_error)]),
    }

def load_cards():
    """(cards, erro): a conferência dos cards nunca derruba o bloco de PRs.
    (None, None) quando ela está desligada."""
    if board.CARDS_ENABLED is False:
        return None, None
    try:
        return board.scan_cards(), None
    except Exception as ex:  # noqa: BLE001 - qualquer falha dos cards vira mensagem no painel
        return [], str(ex)

# --- Histórico ---

def prune_old_reports(today):
    for name in os.listdir(OUT_DIR):
        if name.endswith(".html"):
            os.remove(os.path.join(OUT_DIR, name))
            continue
        try:
            day = datetime.datetime.strptime(name, "%Y-%m-%d.json").date()
        except ValueError:
            continue
        if (today - day).days > KEEP_DAYS:
            os.remove(os.path.join(OUT_DIR, name))

def write_painel(painel, now):
    os.makedirs(OUT_DIR, exist_ok=True)
    path = os.path.join(OUT_DIR, f"{now:%Y-%m-%d}.json")
    with open(path, "w", encoding="utf-8") as f:
        json.dump(painel, f, ensure_ascii=False, indent=2)
    latest = os.path.join(OUT_DIR, "latest.json")
    if os.path.lexists(latest):
        os.remove(latest)
    try:
        os.symlink(path, latest)
    except OSError:
        # No Windows o symlink exige administrador ou modo de desenvolvedor; cai para uma cópia.
        shutil.copyfile(path, latest)
    prune_old_reports(now.date())
    return path

# --- Utas ---

def find_utas():
    """UTAS_EXE (se o arquivo existir) ou o comando utas no PATH; None se não achar."""
    exe = os.environ.get("UTAS_EXE")
    if exe and os.path.isfile(exe):
        return exe
    return shutil.which("utas")

def open_in_utas(path):
    exe = find_utas()
    abspath = os.path.abspath(path)
    if not exe:
        print("Utas não encontrado. Defina UTAS_EXE com o caminho do utas.exe (ou ponha o utas no PATH). "
              f"Painel salvo em: {abspath}", file=sys.stderr)
        return False
    kwargs = {"stdin": subprocess.DEVNULL, "stdout": subprocess.DEVNULL, "stderr": subprocess.DEVNULL}
    if sys.platform != "win32":
        kwargs["start_new_session"] = True
    subprocess.Popen([exe, abspath], **kwargs)
    return True

def utas_url(path):
    """Endereço utas: com o caminho absoluto em percent-encoding."""
    return "utas:" + urllib.parse.quote(os.path.abspath(path), safe="")

def protocol_registered():
    if sys.platform != "win32":
        return False
    try:
        import winreg
        winreg.CloseKey(winreg.OpenKey(winreg.HKEY_CURRENT_USER, r"Software\Classes\utas"))
        return True
    except OSError:
        return False

# --- Notificação ---

def toast_xml(message, path=None, registered=False):
    launch = ""
    if path and registered:
        launch = f' activationType="protocol" launch="{html.escape(utas_url(path))}"'
    return (f'<toast{launch}><visual><binding template="ToastGeneric">'
            f'<text>pr-merge-check</text><text>{html.escape(message)}</text></binding></visual></toast>')

def mac_notifier_args(message, path=None, utas_exe=None):
    args = ["/opt/homebrew/bin/terminal-notifier", "-title", "pr-merge-check", "-message", message,
            "-group", "pr-merge-check"]
    if path and utas_exe:
        args += ["-execute", f"{shlex.quote(utas_exe)} {shlex.quote(os.path.abspath(path))}"]
    return args

def notify(message, path=None):
    """Notificação do sistema: terminal-notifier no macOS, toast pelo PowerShell no Windows.
    Falha calada: a notificação nunca derruba o relatório."""
    try:
        if sys.platform == "darwin":
            subprocess.run(mac_notifier_args(message, path, find_utas()), check=False)
        elif sys.platform == "win32":
            xml = toast_xml(message, path, protocol_registered())
            ps = (
                "[Windows.UI.Notifications.ToastNotificationManager,Windows.UI.Notifications,ContentType=WindowsRuntime]>$null;"
                "[Windows.Data.Xml.Dom.XmlDocument,Windows.Data.Xml.Dom.XmlDocument,ContentType=WindowsRuntime]>$null;"
                "$x=New-Object Windows.Data.Xml.Dom.XmlDocument;$x.LoadXml($env:PRMC_TOAST);"
                r"$app='{1AC14E77-02E7-4E5D-B744-2EB1AE5198B7}\WindowsPowerShell\v1.0\powershell.exe';"
                "[Windows.UI.Notifications.ToastNotificationManager]::CreateToastNotifier($app)"
                ".Show([Windows.UI.Notifications.ToastNotification]::new($x))"
            )
            subprocess.run(["powershell", "-NoProfile", "-NonInteractive", "-Command", ps],
                           check=False, env={**os.environ, "PRMC_TOAST": xml}, capture_output=True)
    except Exception:  # noqa: BLE001, S110 - a notificação nunca derruba o relatório
        pass

def main():
    now = datetime.datetime.now()
    prs = scan()
    cards, cards_error = load_cards()
    path = write_painel(build_painel(prs, cards, cards_error, now), now)

    if "--open" in sys.argv:
        open_in_utas(path)
    if "--no-notify" in sys.argv:
        print(path)
        return
    blocked = [p for p in prs if p["blockers"]]
    msg = (f"{len(blocked)} PR(s) com impeditivo de {len(prs)} abertas" if blocked
           else f"Nenhum impeditivo em {len(prs)} PR(s) abertas")
    notify(msg, path)
    print(path)

if __name__ == "__main__":
    try:
        main()
    except Exception as e:
        notify(f"Falhou: {str(e)[:120]}")
        raise
