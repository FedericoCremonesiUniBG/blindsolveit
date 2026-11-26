/// I dati di default del metodo Old Pochmann con lo schema Speffz: le setup
/// moves di ogni lettera e gli algoritmi, scritti nella forma scritta
/// (`WrittenMove`), con le mosse wide dove servono.
///
/// Sono i dati che `SetupMovesManager` dà finché l'utente non ne salva di
/// suoi, e che i tentativi salvati prima della F8 usano per la revisione
/// (`AttemptPreferences.setupMoves` è null). Le costanti sono testi in
/// notazione; [defaultSetupMovesData] li dà già letti, nella forma in cui
/// l'utente li modifica e li salva.
/// Le setup moves vengono da Federico (05/11/2026). Ogni setup è stata
/// verificata con un modello fisico del cubo in Python, indipendente dal
/// codice: il setup porta lo sticker della lettera nel bersaglio (D per gli
/// spigoli, V per gli angoli), e setup, algoritmo e annullamento insieme
/// scambiano solo il buffer con la lettera, oltre all'effetto che
/// l'algoritmo ha sempre sull'altro tipo di pezzo (gli angoli UBR e URF per
/// la T-perm, gli spigoli UB e UL per la Y-perm ridotta). Anche i centri
/// tornano a posto. La verifica dentro l'app è la card #44.
///
/// Le lettere sono quelle di Speffz. Mancano le lettere degli sticker del
/// buffer (B e M per gli spigoli, A, E e R per gli angoli): non si scambia il
/// buffer con se stesso. Il setup di D (spigoli) e di V (angoli) è vuoto
/// perché lo sticker sta già nel bersaglio. Le altre lettere hanno sempre
/// delle mosse, anche quelle dello stesso pezzo del bersaglio (E per gli
/// spigoli, K e P per gli angoli): il loro sticker è un altro, e il pezzo va
/// capovolto o girato.
library;

import 'package:blindsolveit/entities/setup_algorithm.dart';
import 'package:blindsolveit/entities/setup_moves_data.dart';

/// La lettera del bersaglio degli spigoli: lo sticker U del pezzo UL. È la
/// sola lettera degli spigoli che sta già nel bersaglio, quindi la sola con
/// un setup vuoto.
const edgeTargetLetter = 'D';

/// La lettera del bersaglio degli angoli: lo sticker D del pezzo DFR. È la
/// sola lettera degli angoli che sta già nel bersaglio, quindi la sola con un
/// setup vuoto.
const cornerTargetLetter = 'V';

/// Le setup moves degli spigoli, per lettera di Speffz. Lo spigolo `D` è già
/// nel bersaglio (UL) e non ha mosse di setup.
const defaultEdgeSetups = <String, String>{
  'A': "Lw2 D' L2",
  'C': 'Lw2 D L2',
  'D': '',
  'E': "L Dw' L",
  'F': "Dw' L",
  'G': "L' Dw' L",
  'H': "Dw L'",
  'I': "Lw D' L2",
  'J': 'Dw2 L',
  'K': 'Lw D L2',
  'L': "L'",
  'N': 'Dw L',
  'O': "D2 L' Dw' L",
  'P': "Dw' L'",
  'Q': "Lw' D L2",
  'R': 'L',
  'S': "Lw' D' L2",
  'T': "Dw2 L'",
  'U': "D' L2",
  'V': 'D2 L2',
  'W': 'D L2',
  'X': 'L2',
};

/// Le setup moves degli angoli, per lettera di Speffz. L'angolo `V` è già nel
/// bersaglio (DFR) e non ha mosse di setup.
const defaultCornerSetups = <String, String>{
  'B': 'R2',
  'C': 'F2 D',
  'D': 'F2',
  'F': "F' D",
  'G': "F'",
  'H': "D' R",
  'I': "F R'",
  'J': "R'",
  'K': "F' R'",
  'L': "F2 R'",
  'M': 'F',
  'N': "R' F",
  'O': 'R2 F',
  'P': 'R F',
  'Q': "R D'",
  'S': "D F'",
  'T': 'R',
  'U': 'D',
  'V': '',
  'W': "D'",
  'X': 'D2',
};

/// La T-perm completa: scambia il buffer degli spigoli (UR) con il bersaglio
/// (UL) e, ogni volta, gli angoli UBR e URF.
const defaultEdgeAlgorithm = "R U R' U' R' F R2 U' R' U' R U R' F'";

/// La Y-perm senza la prima e l'ultima mossa: scambia il buffer degli angoli
/// (LBU) con il bersaglio (DFR) e, ogni volta, gli spigoli UB e UL.
const defaultCornerAlgorithm = "R U' R' U' R U R' F' R U R' U' R' F R";

/// Gli algoritmi di parità, il primo è quello predefinito (Ra-perm). Tutti
/// scambiano gli angoli UBR e URF e gli spigoli UB e UL, cioè proprio le due
/// coppie che T-perm e Y-perm ridotta lasciano scambiate quando le lettere
/// sono in numero dispari. Il terzo è quello che esegue Federico: 18 mosse,
/// con lo stesso effetto degli altri due.
const defaultParityAlgorithms = <String>[
  "R U' R' U' R U R D R' U' R D' R' U2 R' U'",
  "R U R' F' R U2 R' U2 R' F R U R U2 R' U'",
  "R U' R' U' R U R' U R' D' R U' R' D R2 U R' U'",
];

/// Gli algoritmi che scambiano il buffer degli spigoli direttamente con uno
/// spigolo, senza setup, per lettera di Speffz: la Ja-perm per A e la
/// Jb-perm per C. Fanno sugli angoli lo stesso effetto fisso della T-perm,
/// quindi si possono usare al suo posto. Per A ce ne sono due, il primo è
/// quello predefinito.
const defaultEdgeShortcuts = <String, List<String>>{
  'A': ["x R2 F R F' R U2 r' U r U2 x'", "U' R' U L' U2 R U' R' U2 R L"],
  'C': ["R U R' F' R U R' U' R' F R2 U' R' U'"],
};

/// I dati di default di Old Pochmann nella forma in cui l'utente li modifica e
/// li salva: le stesse costanti di questo file, già lette.
///
/// Si legge una volta sola, la prima volta che serve. Lancia
/// [FormatException] solo se una costante non è una notazione valida, cosa
/// che il test dei dati di default esclude.
final SetupMovesData defaultSetupMovesData = SetupMovesData(
  edgeSetups: {
    for (final MapEntry(:key, :value) in defaultEdgeSetups.entries)
      key: SetupAlgorithm.parse(value),
  },
  cornerSetups: {
    for (final MapEntry(:key, :value) in defaultCornerSetups.entries)
      key: SetupAlgorithm.parse(value),
  },
  edgeShortcuts: {
    for (final MapEntry(:key, :value) in defaultEdgeShortcuts.entries)
      key: [for (final notation in value) SetupAlgorithm.parse(notation)],
  },
  edgeAlgorithm: SetupAlgorithm.parse(defaultEdgeAlgorithm),
  cornerAlgorithm: SetupAlgorithm.parse(defaultCornerAlgorithm),
  parityAlgorithms: [
    for (final notation in defaultParityAlgorithms)
      SetupAlgorithm.parse(notation),
  ],
);
