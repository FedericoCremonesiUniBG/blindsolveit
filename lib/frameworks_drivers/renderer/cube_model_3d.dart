import 'package:blindsolveit/entities/move.dart';

/// Un punto o un vettore nello spazio del cubo.
///
/// L'origine è il centro del cubo. L'asse x va verso la faccia R, y verso U e
/// z verso F. Le caselle hanno lato 1, quindi il cubo va da -1,5 a 1,5.
final class Vec3 {
  const Vec3(this.x, this.y, this.z);

  final double x;
  final double y;
  final double z;

  Vec3 operator +(Vec3 other) => Vec3(x + other.x, y + other.y, z + other.z);

  Vec3 operator -(Vec3 other) => Vec3(x - other.x, y - other.y, z - other.z);

  Vec3 scaled(num factor) => Vec3(x * factor, y * factor, z * factor);

  double dot(Vec3 other) => x * other.x + y * other.y + z * other.z;

  @override
  bool operator ==(Object other) =>
      other is Vec3 && other.x == x && other.y == y && other.z == z;

  @override
  int get hashCode => Object.hash(x, y, z);

  @override
  String toString() => 'Vec3($x, $y, $z)';
}

/// Una faccia del cubo nel modello 3D: la posizione che l'utente le dà (U è
/// quella in alto) e dove stanno le sue nove caselle.
///
/// Le caselle sono numerate da 0 a 8, per righe, come le legge lo sviluppo
/// piatto e come le numera la stringa di Kociemba: la casella 0 è l'angolo in
/// alto a sinistra guardando la faccia da fuori, con U girata in modo da avere
/// B in alto e D in modo da avere F in alto.
final class CubeFace3D {
  const CubeFace3D._(this.position, this.normal, this.columnAxis, this.rowAxis);

  final Face position;

  /// Il vettore unitario che esce dalla faccia.
  final Vec3 normal;

  /// La direzione in cui crescono le colonne, da sinistra a destra guardando
  /// la faccia da fuori.
  final Vec3 columnAxis;

  /// La direzione in cui crescono le righe, dall'alto in basso guardando la
  /// faccia da fuori.
  final Vec3 rowAxis;

  /// Metà del lato di uno sticker. È meno di 0,5 per lasciare tra gli sticker
  /// un bordo del colore del corpo del cubo.
  static const double stickerHalfSize = 0.46;

  /// Il centro della faccia, a 1,5 dal centro del cubo.
  Vec3 get center => normal.scaled(1.5);

  /// Il centro della casella [index], da 0 a 8.
  Vec3 cellCenter(int index) {
    RangeError.checkValueInInterval(index, 0, 8, 'index');
    return center +
        columnAxis.scaled(index % 3 - 1) +
        rowAxis.scaled(index ~/ 3 - 1);
  }

  /// I quattro vertici dello sticker [index], in senso orario guardando la
  /// faccia da fuori.
  List<Vec3> stickerCorners(int index) =>
      _square(cellCenter(index), stickerHalfSize);

  /// I quattro vertici dell'intera faccia (3x3), che il disegno riempie con il
  /// colore del corpo del cubo prima degli sticker.
  List<Vec3> get bodyCorners => _square(center, 1.5);

  /// Il quadrato di centro [middle] e mezzo lato [half] sul piano della faccia.
  List<Vec3> _square(Vec3 middle, double half) {
    final across = columnAxis.scaled(half);
    final down = rowAxis.scaled(half);
    return [
      middle - across - down,
      middle + across - down,
      middle + across + down,
      middle - across + down,
    ];
  }
}

/// Il modello 3D del cubo: le sei facce con la geometria delle loro caselle.
///
/// Le facce hanno il nome della posizione dell'utente, quindi vanno
/// accoppiate allo stato nel riferimento dell'utente.
abstract final class CubeModel3D {
  /// Le sei facce, nell'ordine di [Face.values] (U, R, F, D, L, B).
  static const faces = <CubeFace3D>[
    CubeFace3D._(Face.up, Vec3(0, 1, 0), Vec3(1, 0, 0), Vec3(0, 0, 1)),
    CubeFace3D._(Face.right, Vec3(1, 0, 0), Vec3(0, 0, -1), Vec3(0, -1, 0)),
    CubeFace3D._(Face.front, Vec3(0, 0, 1), Vec3(1, 0, 0), Vec3(0, -1, 0)),
    CubeFace3D._(Face.down, Vec3(0, -1, 0), Vec3(1, 0, 0), Vec3(0, 0, -1)),
    CubeFace3D._(Face.left, Vec3(-1, 0, 0), Vec3(0, 0, 1), Vec3(0, -1, 0)),
    CubeFace3D._(Face.back, Vec3(0, 0, -1), Vec3(-1, 0, 0), Vec3(0, -1, 0)),
  ];

  /// La faccia in posizione [position].
  static CubeFace3D face(Face position) => faces[position.index];
}
