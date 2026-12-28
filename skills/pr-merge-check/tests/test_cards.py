import datetime
import json
import os
import sys

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "scripts"))
import cards as board
import pytest

NOW = datetime.datetime(2026, 12, 8, 9, 0)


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


def columns(blocks):
    return {b["title"]: b for b in blocks}


def test_cards_nos_tres_niveis_com_detalhes(configured):
    cards = [
        card(1, "error", expected="Desenvolvimento", reason="sem PR",
             prs=[{"repo": "api", "number": 9, "state": "draft", "url": "https://github.com/pr/9"}],
             branches=["feat/x"]),
        card(2, "weak", status="Desenvolvimento", reason="sem branch"),
        card(3, "ok", status="Revisão", expected="Revisão"),
    ]
    painel = board.build_painel(cards, None, NOW)
    assert painel["layout"] == "kanban"
    cols = columns(painel["blocks"])
    assert list(cols) == ["Coluna errada", "Para conferir", "Coluna certa"]
    assert cols["Coluna errada"]["level"] == "error"
    assert cols["Para conferir"]["level"] == "warning"
    assert cols["Coluna certa"]["level"] == "ok"
    wrong = cols["Coluna errada"]["sections"][0]["items"][0]
    assert wrong["overline"] == "Revisão → devia estar em Desenvolvimento"
    assert wrong["title"] == "Card 1 (#1)"
    assert wrong["note"] == "sem PR"
    assert wrong["level"] == "error"
    assert wrong["details"] == [
        {"text": "api #9 — draft", "url": "https://github.com/pr/9"},
        {"text": "branch feat/x"},
    ]
    weak = cols["Para conferir"]["sections"][0]["items"][0]
    assert weak["level"] == "warning"
    assert weak["overline"] == "Desenvolvimento"
    assert cols["Coluna certa"]["sections"][0]["items"][0]["overline"] == "Revisão"


def test_sem_cards_vira_mensagem(configured):
    painel = board.build_painel([], None, NOW)
    assert painel["blocks"] == [{"message": "Nenhum card seu nessas colunas."}]
    assert "layout" not in painel


def test_painel_de_cards_e_completo_e_sem_fonte(configured):
    painel = board.build_painel([card(3, "ok", expected="Revisão")], None, NOW)
    assert painel["kind"] == "painel"
    assert painel["title"] == "Cards do time"
    assert painel["subtitle"] == "08/12/2026 09:00 · Desenvolvimento e Revisão"
    assert len(painel["blocks"]) == 3
    assert "source" not in painel
    json.dumps(painel, ensure_ascii=False)


def test_load_cards_captura_a_excecao(configured, monkeypatch):
    def boom():
        raise RuntimeError("falhou")
    monkeypatch.setattr(board, "scan_cards", boom)
    assert board.load_cards() == ([], "falhou")
    monkeypatch.setattr(board, "scan_cards", lambda: [1])
    assert board.load_cards() == ([1], None)


def test_exemplo_vem_com_placeholders_e_pede_configuracao():
    # A skill versionada é exemplo: sem configurar, não confere cards e diz o que falta.
    assert board.pending_config() == ["CARDS_ENABLED"]
    with pytest.raises(board.NotConfigured, match="CARDS_ENABLED"):
        board.scan_cards()


def test_sem_configuracao_o_painel_sai_com_aviso():
    cards, error = board.load_cards()
    painel = board.build_painel(cards, error, NOW)
    block = painel["blocks"][0]
    assert "title" not in block
    assert painel["title"] == "Cards"
    assert "Primeiro uso" in block["message"]


def test_lista_cada_placeholder_pendente(monkeypatch):
    monkeypatch.setattr(board, "CARDS_ENABLED", True)
    assert board.pending_config() == ["BOARD_TITLE", "ORG", "BOARD", "COL_DEV", "COL_REVIEW",
                                      "COL_DONE", "SPECS_DIR", "REPOS"]
    monkeypatch.setattr(board, "ORG", "minha-org")
    assert "ORG" not in board.pending_config()


def test_colunas_vem_da_configuracao(configured):
    card_ = {"status": "Revisão"}
    merged = [{"repo": "api", "number": 1, "state": "merged"}]
    assert board.evaluate(card_, merged, []) == ("weak", "Entregue", "PRs já mergeadas; o card devia ir para Entregue")
    ready = [{"repo": "api", "number": 1, "state": "ready"}]
    assert board.evaluate(card_, ready, []) == ("ok", "Revisão", "")


def test_write_grava_um_painel_valido(configured, monkeypatch, tmp_path):
    monkeypatch.setattr(board, "scan_cards", lambda: [card(3, "ok", expected="Revisão")])
    path = tmp_path / "cards.json"
    assert board.write_painel(str(path), NOW) is True
    painel = json.loads(path.read_text(encoding="utf-8"))
    assert painel["kind"] == "painel"
    assert painel["title"] == "Cards do time"
    assert len(painel["blocks"]) == 3
    assert "source" not in painel
    assert painel["blocks"][0]["message"] == "Nenhum card."  # coluna vazia continua na tela
    assert painel["blocks"][2]["sections"][0]["items"][0]["title"] == "Card 3 (#3)"


def test_write_duas_vezes_reescreve_sem_acumular(configured, monkeypatch, tmp_path):
    monkeypatch.setattr(board, "scan_cards", lambda: [card(3, "ok", expected="Revisão")])
    path = tmp_path / "cards.json"
    board.write_painel(str(path), NOW)
    board.write_painel(str(path), NOW)
    assert len(json.loads(path.read_text(encoding="utf-8"))["blocks"]) == 3


def test_write_com_falha_da_conferencia_grava_a_mensagem(configured, monkeypatch, tmp_path):
    def boom():
        raise RuntimeError("gh quebrou")
    monkeypatch.setattr(board, "scan_cards", boom)
    path = tmp_path / "cards.json"
    assert board.write_painel(str(path), NOW) is True
    block = json.loads(path.read_text(encoding="utf-8"))["blocks"][0]
    assert block["message"] == "Não consegui validar os cards: gh quebrou"
    assert "sections" not in block


def test_write_com_cards_desligados_nao_cria_e_apaga_o_existente(monkeypatch, tmp_path):
    monkeypatch.setattr(board, "CARDS_ENABLED", False)
    path = tmp_path / "cards.json"
    assert board.write_painel(str(path), NOW) is False
    assert not path.exists()
    path.write_text("{}", encoding="utf-8")
    assert board.write_painel(str(path), NOW) is False
    assert not path.exists()


def test_personalizado_nunca_toca_no_painel_automatico(configured, monkeypatch, tmp_path):
    monkeypatch.setattr(board, "scan_cards", lambda: [card(3, "ok", expected="Revisão")])
    auto = tmp_path / "cards-auto.json"
    auto.write_text('{"kind": "painel"}', encoding="utf-8")
    board.write_painel(str(tmp_path / "cards.json"), NOW)
    monkeypatch.setattr(board, "CARDS_ENABLED", False)
    board.write_painel(str(tmp_path / "cards.json"), NOW)
    assert not (tmp_path / "cards.json").exists()
    assert auto.read_text(encoding="utf-8") == '{"kind": "painel"}'


def test_main_write_sai_com_zero_mesmo_desligado(monkeypatch, tmp_path, capsys):
    monkeypatch.setattr(board, "CARDS_ENABLED", False)
    assert board.main(["--write", str(tmp_path / "cards.json")]) == 0
    assert board.main(["--write"]) == 64
    capsys.readouterr()


def test_check(monkeypatch, capsys):
    assert board.main(["--check"]) == 3
    assert capsys.readouterr().out.startswith("PENDENTE")
    monkeypatch.setattr(board, "CARDS_ENABLED", False)
    assert board.main(["--check"]) == 0


def gh_issue(monkeypatch, cited=(), linked=()):
    """Faz o gh devolver uma issue da pessoa "eu", com as PRs dadas."""
    issue = {"assignees": {"nodes": [{"login": "eu"}]},
             "closedByPullRequestsReferences": {"nodes": list(linked)},
             "timelineItems": {"nodes": [{"source": p} for p in cited] + [{"source": {}}]}}
    monkeypatch.setattr(board, "gh", lambda *a, **k: json.dumps({"data": {"repository": {"issue": issue}}}))


def gh_pr(number, state="OPEN", draft=False, author="eu", owner="minha-org"):
    return {"number": number, "title": f"PR {number}", "url": f"https://github.com/pr/{number}", "state": state,
            "isDraft": draft, "headRefName": "feat/x", "author": {"login": author},
            "repository": {"name": "api", "owner": {"login": owner}}}


ISSUE = {"repo": "api", "number": 7, "title": "Card", "status": "Revisão",
         "url": "https://github.com/minha-org/api/issues/7"}


def test_vincula_pelas_prs_que_citam_a_issue_sem_pitch(configured, monkeypatch):
    gh_issue(monkeypatch, cited=[gh_pr(1), gh_pr(2)], linked=[gh_pr(2)])
    c = board.inspect(ISSUE, {})
    assert [p["number"] for p in c["prs"]] == [1, 2]
    assert (c["level"], c["expected"]) == ("ok", "Revisão")


def test_estados_das_prs_que_citam(configured, monkeypatch):
    gh_issue(monkeypatch, cited=[gh_pr(1, draft=True), gh_pr(2, "MERGED"), gh_pr(3, "CLOSED")])
    assert [p["state"] for p in board.issue_prs(ISSUE)] == ["draft", "merged", "closed"]


def test_citacao_de_outra_pessoa_ou_org_nao_conta_mas_vinculo_conta(configured, monkeypatch):
    gh_issue(monkeypatch, cited=[gh_pr(1, author="outra"), gh_pr(2, owner="fora")], linked=[gh_pr(3, author="outra")])
    assert [p["number"] for p in board.issue_prs(ISSUE)] == [3]


def test_sem_pr_nem_pitch_vira_aviso(configured, monkeypatch):
    gh_issue(monkeypatch)
    c = board.inspect(ISSUE, {})
    assert (c["level"], c["reason"]) == ("weak", "nenhuma PR cita este card no GitHub")


def test_falha_ao_ler_um_card_nao_diz_que_falta_pr(configured, monkeypatch):
    def boom(*a, **k):
        raise RuntimeError("rede fora")
    monkeypatch.setattr(board, "gh", boom)
    assert board.inspect(ISSUE, {})["reason"] == "não consegui ler as PRs do card: rede fora"


def test_sem_pasta_de_specs_nao_procura_pitch(configured, monkeypatch):
    monkeypatch.setattr(board, "SPECS_DIR", "")
    assert board.pitch_index() == {}
