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


def titles(block):
    return {s["title"]: s for s in block["sections"]}


def test_cards_nos_tres_niveis_com_detalhes(configured):
    cards = [
        card(1, "error", expected="Desenvolvimento", reason="sem PR",
             prs=[{"repo": "api", "number": 9, "state": "draft", "url": "https://github.com/pr/9"}],
             branches=["feat/x"]),
        card(2, "weak", status="Desenvolvimento", reason="sem branch"),
        card(3, "ok", status="Revisão", expected="Revisão"),
    ]
    block = board.cards_block(cards, None)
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


def test_sem_cards_vira_mensagem(configured):
    assert board.cards_block([], None)["message"] == "Nenhum card seu nessas colunas."


def test_painel_de_cards_e_completo_e_sem_fonte(configured):
    painel = board.build_painel([card(3, "ok", expected="Revisão")], None, NOW)
    assert painel["kind"] == "painel"
    assert painel["title"] == "Cards do time"
    assert painel["subtitle"] == "08/12/2026 09:00"
    assert len(painel["blocks"]) == 1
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
    assert block["title"] == "Cards"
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
    assert len(painel["blocks"]) == 1
    assert "source" not in painel
    assert painel["blocks"][0]["sections"][0]["title"] == "Coluna certa"


def test_write_duas_vezes_reescreve_sem_acumular(configured, monkeypatch, tmp_path):
    monkeypatch.setattr(board, "scan_cards", lambda: [card(3, "ok", expected="Revisão")])
    path = tmp_path / "cards.json"
    board.write_painel(str(path), NOW)
    board.write_painel(str(path), NOW)
    assert len(json.loads(path.read_text(encoding="utf-8"))["blocks"]) == 1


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
