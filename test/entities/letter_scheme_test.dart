import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/letter_scheme.dart';
import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/orientation.dart';

import '../fixtures/sticker_text.dart';

/// Le 24 lettere di Speffz.
const _alphabet = 'ABCDEFGHIJKLMNOPQRSTUVWX';

/// Le facce dell'utente su cui stanno le lettere, quattro per faccia: A-D su
/// U, E-H su L, I-L su F, M-P su R, Q-T su B, U-X su D.
const _speffzFaces = [
  Face.up,
  Face.left,
  Face.front,
  Face.right,
  Face.back,
  Face.down,
];

/// Gli sticker di angolo di Speffz, nell'ordine delle lettere A-X, scritti
/// nei nomi delle facce dell'utente. Il modello indipendente in Python non
/// parte da un elenco: applica la regola dello schema (per ogni faccia,
/// nell'ordine U, L, F, R, B, D, quattro angoli dall'alto a sinistra in senso
/// orario) agli sticker di un cubo fisico in 3D.
final _speffzCorners =
    ('ULB UBR URF UFL ' // A-D, faccia U
            'LBU LUF LFD LDB ' // E-H, faccia L
            'FLU FUR FRD FDL ' // I-L, faccia F
            'RFU RUB RBD RDF ' // M-P, faccia R
            'BRU BUL BLD BDR ' // Q-T, faccia B
            'DLF DFR DRB DBL' // U-X, faccia D
            )
        .split(' ');

/// Gli sticker di spigolo di Speffz, nell'ordine delle lettere A-X, con la
/// stessa regola (quattro spigoli per faccia: in alto, a destra, in basso, a
/// sinistra).
final _speffzEdges =
    ('UB UR UF UL ' // A-D, faccia U
            'LU LF LD LB ' // E-H, faccia L
            'FU FR FD FL ' // I-L, faccia F
            'RU RB RD RF ' // M-P, faccia R
            'BU BL BD BR ' // Q-T, faccia B
            'DF DR DB DL' // U-X, faccia D
            )
        .split(' ');

/// Le 24 orientazioni, date da faccia del cubo in alto e davanti, e come
/// cambiano le lettere: la lettera in posizione `i` è quella che l'utente
/// legge su uno sticker che con l'orientazione standard ha la lettera
/// `_alphabet[i]`. Per esempio con alto D e davanti F (z2) lo sticker A si
/// legge W. Angoli e spigoli cambiano nello stesso modo, quindi la stringa
/// vale per tutti e due. Vengono dallo stesso modello in Python (rotazioni 3D
/// degli sticker), controllato anche cambiando i nomi delle facce una per una.
const _seenWhenHeld = <(Face, Face, String)>[
  (Face.up, Face.right, 'BCDAQRSTEFGHIJKLMNOPXUVW'),
  (Face.up, Face.front, 'ABCDEFGHIJKLMNOPQRSTUVWX'),
  (Face.up, Face.left, 'DABCIJKLMNOPQRSTEFGHVWXU'),
  (Face.up, Face.back, 'CDABMNOPQRSTEFGHIJKLWXUV'),
  (Face.right, Face.up, 'LIJKUVWXPMNOCDABFGHETQRS'),
  (Face.right, Face.front, 'HEFGXUVWLIJKDABCRSTQPMNO'),
  (Face.right, Face.down, 'TQRSWXUVHEFGABCDNOPMLIJK'),
  (Face.right, Face.back, 'PMNOVWXUTQRSBCDAJKLIHEFG'),
  (Face.front, Face.up, 'KLIJPMNOCDABFGHEUVWXQRST'),
  (Face.front, Face.right, 'OPMNTQRSBCDAJKLIVWXUEFGH'),
  (Face.front, Face.down, 'STQRHEFGABCDNOPMWXUVIJKL'),
  (Face.front, Face.left, 'GHEFLIJKDABCRSTQXUVWMNOP'),
  (Face.down, Face.right, 'XUVWSTQROPMNKLIJGHEFBCDA'),
  (Face.down, Face.front, 'WXUVOPMNKLIJGHEFSTQRCDAB'),
  (Face.down, Face.left, 'VWXUKLIJGHEFSTQROPMNDABC'),
  (Face.down, Face.back, 'UVWXGHEFSTQROPMNKLIJABCD'),
  (Face.left, Face.up, 'JKLICDABFGHEUVWXPMNORSTQ'),
  (Face.left, Face.front, 'NOPMBCDAJKLIVWXUTQRSFGHE'),
  (Face.left, Face.down, 'RSTQABCDNOPMWXUVHEFGJKLI'),
  (Face.left, Face.back, 'FGHEDABCRSTQXUVWLIJKNOPM'),
  (Face.back, Face.up, 'IJKLFGHEUVWXPMNOCDABSTQR'),
  (Face.back, Face.right, 'EFGHRSTQXUVWLIJKDABCOPMN'),
  (Face.back, Face.down, 'QRSTNOPMWXUVHEFGABCDKLIJ'),
  (Face.back, Face.left, 'MNOPJKLIVWXUTQRSBCDAGHEF'),
];

void main() {
  final speffz = LetterScheme.speffz;
  const standard = Orientation.standard;

  group('LetterScheme.speffz con orientazione standard', () {
    test('angoli: dallo sticker alla lettera e ritorno', () {
      for (var i = 0; i < 24; i++) {
        final sticker = cornerSticker(_speffzCorners[i]);

        expect(
          speffz.letterOfCorner(sticker, standard),
          _alphabet[i],
          reason: 'sticker ${_speffzCorners[i]}',
        );
        expect(
          speffz.cornerWithLetter(_alphabet[i], standard),
          sticker,
          reason: 'lettera ${_alphabet[i]}',
        );
      }
    });

    test('spigoli: dallo sticker alla lettera e ritorno', () {
      for (var i = 0; i < 24; i++) {
        final sticker = edgeSticker(_speffzEdges[i]);

        expect(
          speffz.letterOfEdge(sticker, standard),
          _alphabet[i],
          reason: 'sticker ${_speffzEdges[i]}',
        );
        expect(
          speffz.edgeWithLetter(_alphabet[i], standard),
          sticker,
          reason: 'lettera ${_alphabet[i]}',
        );
      }
    });

    test('le lettere sono quattro per faccia, in ordine U, L, F, R, B, D', () {
      for (var i = 0; i < 24; i++) {
        final face = _speffzFaces[i ~/ 4];

        expect(
          speffz.cornerWithLetter(_alphabet[i], standard).face,
          face,
          reason: 'angolo ${_alphabet[i]}',
        );
        expect(
          speffz.edgeWithLetter(_alphabet[i], standard).face,
          face,
          reason: 'spigolo ${_alphabet[i]}',
        );
      }
    });

    test('casi noti: angolo UFR, spigoli UF e UR, esempi dei requisiti', () {
      // I tre sticker dell'angolo UFR sono C, J e M.
      expect(speffz.letterOfCorner(cornerSticker('URF'), standard), 'C');
      expect(speffz.letterOfCorner(cornerSticker('FUR'), standard), 'J');
      expect(speffz.letterOfCorner(cornerSticker('RFU'), standard), 'M');
      // Gli sticker dello spigolo UF sono C e I, quelli dello spigolo UR B e M.
      expect(speffz.letterOfEdge(edgeSticker('UF'), standard), 'C');
      expect(speffz.letterOfEdge(edgeSticker('FU'), standard), 'I');
      expect(speffz.letterOfEdge(edgeSticker('UR'), standard), 'B');
      expect(speffz.letterOfEdge(edgeSticker('RU'), standard), 'M');
      // Esempi dei requisiti: lo sticker F dello spigolo FL è L, e le lettere
      // R, V e W sono gli sticker B di BL, D di DR e D di DB.
      expect(speffz.letterOfEdge(edgeSticker('FL'), standard), 'L');
      expect(speffz.letterOfEdge(edgeSticker('BL'), standard), 'R');
      expect(speffz.letterOfEdge(edgeSticker('DR'), standard), 'V');
      expect(speffz.letterOfEdge(edgeSticker('DB'), standard), 'W');
    });

    test('rifiuta le lettere che non sono nello schema', () {
      for (final letter in ['Y', 'a', '', 'AB']) {
        expect(
          () => speffz.cornerWithLetter(letter, standard),
          throwsArgumentError,
          reason: 'angolo "$letter"',
        );
        expect(
          () => speffz.edgeWithLetter(letter, standard),
          throwsArgumentError,
          reason: 'spigolo "$letter"',
        );
      }
    });

    test('nome e lettere dello schema', () {
      expect(speffz.name, 'Speffz');
      expect(speffz.letters, _alphabet.split(''));
      expect(() => speffz.letters.add('Y'), throwsUnsupportedError);
    });
  });

  group('LetterScheme.speffz con le altre orientazioni', () {
    test('le lettere delle 24 orientazioni coincidono con il modello', () {
      final covered = {
        for (final (top, front, _) in _seenWhenHeld)
          Orientation.fromTopAndFront(top: top, front: front),
      };
      expect(covered, hasLength(24));

      for (final (top, front, expected) in _seenWhenHeld) {
        final orientation = Orientation.fromTopAndFront(top: top, front: front);
        for (var i = 0; i < 24; i++) {
          final where =
              'alto ${top.letter}, davanti ${front.letter}, '
              'sticker ${_alphabet[i]}';

          expect(
            speffz.letterOfCorner(
              speffz.cornerWithLetter(_alphabet[i], standard),
              orientation,
            ),
            expected[i],
            reason: 'angolo, $where',
          );
          expect(
            speffz.letterOfEdge(
              speffz.edgeWithLetter(_alphabet[i], standard),
              orientation,
            ),
            expected[i],
            reason: 'spigolo, $where',
          );
        }
      }
    });

    test('z2: con il giallo in alto lo sticker A si legge W', () {
      final z2 = Orientation.fromTopAndFront(top: Face.down, front: Face.front);

      // L'utente vede in basso ciò che il cubo chiama U e a destra ciò che
      // chiama L: lo sticker U dell'angolo ULB sta, per lui, nell'angolo in
      // basso a destra dietro (DRB) e la sua lettera è W.
      expect(speffz.letterOfCorner(cornerSticker('ULB'), z2), 'W');
      expect(speffz.letterOfCorner(cornerSticker('URF'), z2), 'U');
      expect(speffz.letterOfCorner(cornerSticker('FUR'), z2), 'L');
      expect(speffz.letterOfEdge(edgeSticker('UF'), z2), 'U');
      expect(speffz.letterOfEdge(edgeSticker('FL'), z2), 'J');
      // E nell'altro verso: la lettera W dell'utente è sullo sticker U di ULB
      // del cubo, e la J degli spigoli sullo sticker F di FL.
      expect(speffz.cornerWithLetter('W', z2), cornerSticker('ULB'));
      expect(speffz.edgeWithLetter('J', z2), edgeSticker('FL'));
    });

    test('y: le lettere delle facce laterali passano alla faccia accanto', () {
      // Con y il cubo ha U in alto e R davanti: ciò che il cubo chiama B è
      // alla destra dell'utente e ciò che chiama L è dietro.
      final y = Orientation.fromTopAndFront(top: Face.up, front: Face.right);

      expect(speffz.letterOfCorner(cornerSticker('ULB'), y), 'B');
      expect(speffz.letterOfCorner(cornerSticker('LBU'), y), 'Q');
      expect(speffz.letterOfEdge(edgeSticker('UB'), y), 'B');
      expect(speffz.letterOfEdge(edgeSticker('UL'), y), 'A');
    });

    test('con ogni orientazione ogni lettera ha uno sticker e uno solo', () {
      for (final orientation in Orientation.all) {
        final corners = {
          for (final letter in _alphabet.split(''))
            speffz.cornerWithLetter(letter, orientation),
        };
        final edges = {
          for (final letter in _alphabet.split(''))
            speffz.edgeWithLetter(letter, orientation),
        };

        expect(corners, hasLength(24), reason: '$orientation');
        expect(edges, hasLength(24), reason: '$orientation');
        for (final letter in _alphabet.split('')) {
          expect(
            speffz.letterOfCorner(
              speffz.cornerWithLetter(letter, orientation),
              orientation,
            ),
            letter,
            reason: '$orientation, angolo $letter',
          );
          expect(
            speffz.letterOfEdge(
              speffz.edgeWithLetter(letter, orientation),
              orientation,
            ),
            letter,
            reason: '$orientation, spigolo $letter',
          );
        }
      }
    });

    test('le lettere di una faccia stanno sulla faccia del cubo vista lì', () {
      for (final orientation in Orientation.all) {
        for (var i = 0; i < 24; i++) {
          final cubeFace = orientation.cubeFaceAt(_speffzFaces[i ~/ 4]);

          expect(
            speffz.cornerWithLetter(_alphabet[i], orientation).face,
            cubeFace,
            reason: '$orientation, angolo ${_alphabet[i]}',
          );
          expect(
            speffz.edgeWithLetter(_alphabet[i], orientation).face,
            cubeFace,
            reason: '$orientation, spigolo ${_alphabet[i]}',
          );
        }
      }
    });
  });
}
