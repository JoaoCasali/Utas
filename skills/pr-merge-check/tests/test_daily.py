import datetime
import json
import os
import sys
import urllib.parse

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "scripts"))
import cards as board
import daily
import pytest

NOW = datetime.datetime(2026, 12, 8, 9, 0)


def pr(number, title="Titulo", blockers=(), awaiting=False, **extra):
    return {
        "repo": "minha-org/api", "number": number, "title": title, "url": f"https://github.com/pr/{number}",
        "branch": f"feat/x{number}", "base": "main", "blockers": list(blockers), "awaiting_review": awaiting,
        "unresolved_threads": 2, "failed_checks": ["lint"], **extra,
    }


def card(number, level, status="Revisão", expected=None, reason="", prs=(), branches=()):
    return {
        "number": number, "title": f"Card {number}", "url": f"https://github.com/card/{number}",
        "status": status, "level": level, "expected": expected, "reason": reason,
        "prs": list(prs), "branches": list(branches),
    }


CONFIG = {
    "CARDS_ENABLED": True, "BOARD_TITLE": "Cards do time", "ORG": "minha-org", "BOARD": 1,
    "REPOS": ["api"], "COL_DEV": "Desenvolvimento", "COL_REVIEW": "Revisão", "COL_DONE": "Entregue",
    "SPECS_DIR": "~/specs",
}


@pytest.fixture
def configured(monkeypatch):
    for name, value in CONFIG.items():
        monkeypatch.setattr(board, name, value)


def titles(block):
    return {s["title"]: s for s in block["sections"]}


def test_prs_em_tres_secoes_com_tags_so_no_impeditivo():
    prs = [
        pr(1, blockers=["conflict", "ci_failed", "unresolved_comments"]),
        pr(2),
        pr(3, awaiting=True),
    ]
    sections = titles(daily.prs_block(prs))
    assert sections["Com impeditivo"]["level"] == "error"
    assert sections["Prontas para merge"]["level"] == "ok"
    assert sections["Aguardando review"]["level"] == "neutral"
    blocked = sections["Com impeditivo"]["items"][0]
    assert blocked["tags"] == ["conflito com a base", "CI falhando: lint", "2 thread(s) aberta(s)"]
    assert blocked["overline"] == "api"
    assert blocked["title"] == "Titulo (#1)"
    assert blocked["subtitle"] == "feat/x1 → main"
    assert blocked["url"] == "https://github.com/pr/1"
    assert sections["Prontas para merge"]["items"][0]["tags"] == []
    assert sections["Aguardando review"]["items"][0]["tags"] == []


def test_secao_vazia_e_omitida():
    sections = titles(daily.prs_block([pr(1)]))
    assert list(sections) == ["Prontas para merge"]


def test_nenhuma_pr_vira_mensagem():
    block = daily.prs_block([])
    assert block["message"] == "Nenhuma PR aberta."
    assert "sections" not in block


def test_cards_nos_tres_niveis_com_detalhes(configured):
    cards = [
        card(1, "error", expected="Desenvolvimento", reason="sem PR",
             prs=[{"repo": "api", "number": 9, "state": "draft", "url": "https://github.com/pr/9"}],
             branches=["feat/x"]),
        card(2, "weak", status="Desenvolvimento", reason="sem branch"),
        card(3, "ok", status="Revisão", expected="Revisão"),
    ]
    block = daily.cards_block(cards, None)
    assert block["title"] == "Cards do time"
    assert block["subtitle"] == "Desenvolvimento e Revisão"
    sections = titles(block)
    assert sections["Coluna errada"]["level"] == "error"
    assert sections["Para conferir"]["level"] == "warning"
    assert sections["Coluna certa"]["level"] == "ok"
    wrong = sections["Coluna errada"]["items"][0]
    assert wrong["overline"] == "Revisão → devia estar em Desenvolvimento"
    assert wrong["title"] == "Card 1 (#1)"
    assert wrong["note"] == "sem PR"
    assert wrong["level"] == "error"
    assert wrong["details"] == [
        {"text": "api #9 — draft", "url": "https://github.com/pr/9"},
        {"text": "branch feat/x"},
    ]
    weak = sections["Para conferir"]["items"][0]
    assert weak["level"] == "warning"
    assert weak["overline"] == "Desenvolvimento"
    assert sections["Coluna certa"]["items"][0]["overline"] == "Revisão"


def test_erro_nos_cards_vira_mensagem_e_o_bloco_de_prs_sai_completo(configured):
    painel = daily.build_painel([pr(1), pr(2, blockers=["draft"])], [], "gh quebrou", NOW)
    prs_block, cards_block = painel["blocks"]
    assert cards_block["message"] == "Não consegui validar os cards: gh quebrou"
    assert "sections" not in cards_block
    assert list(titles(prs_block)) == ["Com impeditivo", "Prontas para merge"]


def test_sem_cards_vira_mensagem(configured):
    assert daily.cards_block([], None)["message"] == "Nenhum card seu nessas colunas."


def test_painel_tem_kind_titulo_e_subtitulo(configured):
    painel = daily.build_painel([], [], None, NOW)
    assert painel["kind"] == "painel"
    assert painel["title"] == "PRs abertas"
    assert painel["subtitle"] == "08/12/2026 09:00"
    assert len(painel["blocks"]) == 2
    json.dumps(painel, ensure_ascii=False)


def test_load_cards_captura_a_excecao(configured, monkeypatch):
    def boom():
        raise RuntimeError("falhou")
    monkeypatch.setattr(board, "scan_cards", boom)
    assert daily.load_cards() == ([], "falhou")
    monkeypatch.setattr(board, "scan_cards", lambda: [1])
    assert daily.load_cards() == ([1], None)


def test_exemplo_vem_com_placeholders_e_pede_configuracao():
    # A skill versionada é exemplo: sem configurar, não confere cards e diz o que falta.
    assert board.pending_config() == ["CARDS_ENABLED"]
    with pytest.raises(board.NotConfigured, match="CARDS_ENABLED"):
        board.scan_cards()


def test_sem_configuracao_o_painel_sai_com_prs_e_aviso(monkeypatch):
    cards, error = daily.load_cards()
    painel = daily.build_painel([pr(1)], cards, error, NOW)
    prs_block, cards_block = painel["blocks"]
    assert list(titles(prs_block)) == ["Prontas para merge"]
    assert cards_block["title"] == "Cards"
    assert "Primeiro uso" in cards_block["message"]


def test_lista_cada_placeholder_pendente(monkeypatch):
    monkeypatch.setattr(board, "CARDS_ENABLED", True)
    assert board.pending_config() == ["BOARD_TITLE", "ORG", "BOARD", "COL_DEV", "COL_REVIEW",
                                      "COL_DONE", "SPECS_DIR", "REPOS"]
    monkeypatch.setattr(board, "ORG", "minha-org")
    assert "ORG" not in board.pending_config()


def test_cards_desligados_somem_do_painel(monkeypatch):
    monkeypatch.setattr(board, "CARDS_ENABLED", False)
    assert board.pending_config() == []
    cards, error = daily.load_cards()
    assert (cards, error) == (None, None)
    assert len(daily.build_painel([pr(1)], cards, error, NOW)["blocks"]) == 1


def test_colunas_vem_da_configuracao(configured):
    card = {"status": "Revisão"}
    merged = [{"repo": "api", "number": 1, "state": "merged"}]
    assert board.evaluate(card, merged, []) == ("weak", "Entregue", "PRs já mergeadas; o card devia ir para Entregue")
    ready = [{"repo": "api", "number": 1, "state": "ready"}]
    assert board.evaluate(card, ready, []) == ("ok", "Revisão", "")


def test_prune_old_reports(tmp_path, monkeypatch):
    monkeypatch.setattr(daily, "OUT_DIR", str(tmp_path))
    for name in ["2026-11-01.json", "2026-11-30.json", "2026-12-08.json", "latest.json",
                 "2026-12-08.html", "latest.html", "outro.txt"]:
        (tmp_path / name).write_text("x")
    daily.prune_old_reports(datetime.date(2026, 12, 8))
    assert sorted(os.listdir(tmp_path)) == ["2026-11-30.json", "2026-12-08.json", "latest.json", "outro.txt"]


def test_write_painel_grava_o_dia_e_o_latest(tmp_path, monkeypatch):
    monkeypatch.setattr(daily, "OUT_DIR", str(tmp_path))
    painel = daily.build_painel([pr(1)], [], None, NOW)
    path = daily.write_painel(painel, NOW)
    assert os.path.basename(path) == "2026-12-08.json"
    for name in (path, str(tmp_path / "latest.json")):
        with open(name, encoding="utf-8") as f:
            assert json.load(f)["kind"] == "painel"
    # Rodar de novo no mesmo dia substitui os arquivos sem erro.
    daily.write_painel(painel, NOW)


def test_utas_url_codifica_espaco_e_acento():
    path = os.path.join(os.sep, "tmp", "João Silva", "painel.json")
    url = daily.utas_url(path)
    assert url.startswith("utas:")
    assert " " not in url and "ã" not in url
    assert urllib.parse.unquote(url[len("utas:"):]) == os.path.abspath(path)


def test_find_utas(tmp_path, monkeypatch):
    exe = tmp_path / "utas.exe"
    exe.write_text("x")
    monkeypatch.setenv("UTAS_EXE", str(exe))
    assert daily.find_utas() == str(exe)
    monkeypatch.setenv("UTAS_EXE", str(tmp_path / "nao-existe.exe"))
    monkeypatch.setattr(daily.shutil, "which", lambda name: "/usr/bin/utas")
    assert daily.find_utas() == "/usr/bin/utas"
    monkeypatch.delenv("UTAS_EXE")
    monkeypatch.setattr(daily.shutil, "which", lambda name: None)
    assert daily.find_utas() is None


def test_open_in_utas_chama_o_executavel(tmp_path, monkeypatch):
    calls = []
    monkeypatch.setattr(daily, "find_utas", lambda: "utas.exe")
    monkeypatch.setattr(daily.subprocess, "Popen", lambda args, **kw: calls.append(args))
    assert daily.open_in_utas(str(tmp_path / "p.json")) is True
    assert calls == [["utas.exe", str(tmp_path / "p.json")]]


def test_open_in_utas_sem_utas_avisa_e_nao_falha(tmp_path, monkeypatch, capsys):
    monkeypatch.setattr(daily, "find_utas", lambda: None)
    assert daily.open_in_utas(str(tmp_path / "p.json")) is False
    err = capsys.readouterr().err
    assert "UTAS_EXE" in err and "p.json" in err


def test_toast_so_tem_launch_com_o_protocolo_registrado():
    path = os.path.join(os.sep, "tmp", "João Silva", "p.json")
    com = daily.toast_xml("msg", path, registered=True)
    assert 'activationType="protocol"' in com
    assert 'launch="utas:' in com
    assert "Jo%C3%A3o%20Silva" in com
    sem = daily.toast_xml("msg", path, registered=False)
    assert "launch" not in sem and "<text>msg</text>" in sem
    assert "launch" not in daily.toast_xml("msg", None, registered=True)


def test_notificacao_do_mac_usa_execute_quando_acha_o_utas():
    path = os.path.join(os.sep, "tmp", "a b", "p.json")
    args = daily.mac_notifier_args("msg", path, "/Apps/Utas App/utas")
    assert "-open" not in args
    assert args[args.index("-execute") + 1] == f"'/Apps/Utas App/utas' '{os.path.abspath(path)}'"
    assert "-execute" not in daily.mac_notifier_args("msg", "/tmp/p.json", None)
