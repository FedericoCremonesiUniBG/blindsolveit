import 'package:blindsolveit/interface_adapters/presenters/flat_net.dart';
import 'package:blindsolveit/use_cases/connection_status.dart';
import 'package:blindsolveit/use_cases/interfaces/i_cube_connection.dart';

/// A che punto è la verifica dello stato del cubo, che segue ogni connessione.
enum StateCheckStep {
  /// Nessuna domanda all'utente: il cubo non è connesso, oppure la verifica è
  /// finita.
  none,

  /// Si attende lo stato interno del cubo.
  requesting,

  /// Lo stato proposto è sullo schermo e si chiede se coincide con il cubo che
  /// l'utente ha in mano.
  askingMatch,

  /// Lo stato proposto non coincide: si chiede se il cubo è risolto.
  askingSolved,

  /// Il cubo non ha risposto: l'utente può riprovare.
  failed,
}

/// Tutto ciò che la schermata di connessione mostra, in un momento preciso.
///
/// La crea `ConnectionPresenter` a ogni cambiamento e non cambia mai dopo la
/// creazione. Non contiene testi: quelli stanno in `AppStrings`, scelti dalla
/// schermata in base ai valori di questa classe.
final class ConnectionViewState {
  const ConnectionViewState({
    this.status = const Disconnected(),
    this.foundCubes = const [],
    this.isSearching = false,
    this.searchFailed = false,
    this.step = StateCheckStep.none,
    this.proposedNet,
    this.knownNet,
    this.batteryLevel,
  });

  /// A che punto è la connessione.
  final ConnectionStatus status;

  /// I cubi trovati dalla ricerca in corso o dall'ultima, nell'ordine in cui
  /// sono comparsi.
  final List<FoundCube> foundCubes;

  /// Vero finché la ricerca è attiva.
  final bool isSearching;

  /// Vero se l'ultima ricerca si è fermata per un errore (Bluetooth spento,
  /// permessi negati).
  final bool searchFailed;

  /// La domanda che la schermata deve fare all'utente dopo la connessione.
  final StateCheckStep step;

  /// Lo stato proposto dal cubo, da mostrare mentre [step] è
  /// [StateCheckStep.askingMatch]. Negli altri passi è nullo.
  final FlatNet? proposedNet;

  /// Lo stato che l'app conosce del cubo, aggiornato a ogni mossa. Nullo se è
  /// sconosciuto.
  final FlatNet? knownNet;

  /// Il livello della batteria in percentuale, se il cubo lo ha comunicato.
  final int? batteryLevel;
}
