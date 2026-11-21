import 'package:blindsolveit/entities/data_category.dart';
import 'package:blindsolveit/entities/saved_attempt.dart';
import 'package:blindsolveit/entities/setup_moves_data.dart';
import 'package:blindsolveit/entities/user_preferences.dart';
import 'package:blindsolveit/entities/word_associations.dart';

/// I dati di una categoria così come stanno in un file di esportazione: ciò
/// che si legge dal file prima di importarlo, e ciò che si scrive nel file
/// quando si esporta.
///
/// Ogni sottoclasse porta i dati di una sola [DataCategory]. Il file non sa
/// niente di come i dati stanno sul telefono: è il caso d'uso a metterli al
/// loro posto.
sealed class DataPackage {
  const DataPackage();

  /// La categoria dei dati.
  DataCategory get category;
}

/// Le solve salvate. Gli id che hanno non contano: il deposito ne dà di nuovi
/// quando le aggiunge.
final class SolvesPackage extends DataPackage {
  /// Le [solves], nell'ordine dato. La lista si copia e non si può
  /// modificare.
  SolvesPackage(Iterable<SavedAttempt> solves)
    : solves = List<SavedAttempt>.unmodifiable(solves);

  /// Le solve, dalla più vecchia alla più recente.
  final List<SavedAttempt> solves;

  @override
  DataCategory get category => DataCategory.solves;
}

/// Le preferenze: metodo, schema di lettere e orientazione.
final class PreferencesPackage extends DataPackage {
  const PreferencesPackage(this.preferences);

  final UserPreferences preferences;

  @override
  DataCategory get category => DataCategory.preferences;
}

/// Le setup moves e gli algoritmi.
final class SetupMovesPackage extends DataPackage {
  const SetupMovesPackage(this.data);

  final SetupMovesData data;

  @override
  DataCategory get category => DataCategory.setupMoves;
}

/// Le associazioni tra coppie di lettere e parole.
final class AssociationsPackage extends DataPackage {
  const AssociationsPackage(this.associations);

  final WordAssociations associations;

  @override
  DataCategory get category => DataCategory.associations;
}
