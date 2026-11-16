/// Il tipo di un blocco di Old Pochmann.
enum BlockKind {
  /// Una lettera degli spigoli: setup, T-perm e annullamento del setup, oppure
  /// una scorciatoia (in Speffz le J-perm per A e per C).
  edge,

  /// Una lettera degli angoli: setup, Y-perm senza la prima e l'ultima mossa
  /// e annullamento del setup.
  corner,

  /// L'algoritmo di parità, che non ha lettera.
  parity,
}
