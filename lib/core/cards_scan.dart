import '../models/cards.dart';
import '../models/painel.dart';
import 'cards_regras.dart';
import 'gh.dart';
import 'github_card_prs.dart';
import 'github_cards.dart';
import 'paralelo.dart';

/// Quantos cards têm as PRs lidas ao mesmo tempo.
const maxCardsEmParalelo = 6;

/// Lê os cards do board, as PRs de cada um e os confere pelas regras.
///
/// Falha ao ler o board sobe como exceção; falha nas PRs de um card o marca
/// como aviso, com o erro, sem derrubar os outros.
Future<List<CardStatus>> scanCards(
  GhRunner gh,
  GithubCardsSource source,
) async {
  final cards = await lerCards(gh, source);
  return emFila(cards, maxCardsEmParalelo, (card) async {
    try {
      final prs = await lerPrsDoCard(gh, card, owner: source.owner);
      return avaliar(card, prs, source.rules);
    } catch (e) {
      // Sem o gh, sem login ou sem permissão, nenhum card vai funcionar.
      if (e is GhNaoInstalado ||
          e is GhNaoAutenticado ||
          e is GhSemPermissao) {
        rethrow;
      }
      return CardStatus(
        card: card,
        result: CardResult.warning,
        reason: 'não consegui ler as PRs do card: $e',
      );
    }
  });
}
