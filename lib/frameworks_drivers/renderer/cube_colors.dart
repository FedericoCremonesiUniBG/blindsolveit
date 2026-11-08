import 'package:flutter/material.dart';

import 'package:blindsolveit/entities/move.dart';

/// I colori dei sei centri di un cubo con lo schema standard, uno per ogni
/// faccia del cubo (il nome del centro, non la posizione in cui l'utente tiene
/// la faccia).
///
/// Li usano sia lo sviluppo piatto sia la vista 3D, così lo stesso sticker ha
/// lo stesso colore in tutte e due.
const cubeFaceColors = <Face, Color>{
  Face.up: Colors.white,
  Face.right: Colors.red,
  Face.front: Colors.green,
  Face.down: Colors.yellow,
  Face.left: Colors.orange,
  Face.back: Colors.blue,
};
