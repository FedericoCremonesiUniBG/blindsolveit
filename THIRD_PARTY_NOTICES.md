# Avvisi sul codice di terzi

Questo file riporta le licenze del codice di terzi che BlindSolveIT riusa o traduce. Le licenze MIT chiedono di conservare l'avviso di copyright e il testo del permesso in tutte le copie o parti sostanziali del software: per questo i testi originali sono riportati per intero più sotto.

La licenza con cui verrà rilasciato il codice scritto dall'autore di BlindSolveIT non è ancora stata scelta. Finché non è indicata, quel codice resta coperto dal diritto d'autore e non può essere riutilizzato senza il permesso dell'autore. Il codice di terzi elencato in questo file mantiene invece le licenze originali.

## Codice tradotto in Dart

Il driver del GAN i4 e alcune funzioni di `entities/` sono traduzioni in Dart di codice TypeScript di due librerie con licenza MIT:

- gan-web-bluetooth, di Andy Fedotov: https://github.com/afedotov/gan-web-bluetooth;
- smartcube-web-bluetooth, di Pau Oliva e Andy Fedotov: https://github.com/poliva/smartcube-web-bluetooth.

I file tradotti, con l'origine di ciascuno, sono:

| File di BlindSolveIT | Origine |
|---|---|
| `lib/frameworks_drivers/gan_driver/gan_constants.dart` | `gan-cube-definitions.ts` di gan-web-bluetooth |
| `lib/frameworks_drivers/gan_driver/gan_encrypter.dart` | `GanGen2CubeEncrypter`, in `gan-cube-encrypter.ts` di gan-web-bluetooth |
| `lib/frameworks_drivers/gan_driver/gan_message_view.dart` | `GanProtocolMessageView`, in `gan-cube-protocol.ts` di gan-web-bluetooth |
| `lib/frameworks_drivers/gan_driver/gan_mac.dart` | `extractMAC`, in `gan-smart-cube.ts` di gan-web-bluetooth |
| `lib/frameworks_drivers/gan_driver/gan_commands.dart` | byte dei comandi del protocollo Gen4, in `gan-cube-protocol.ts` di gan-web-bluetooth |
| `lib/frameworks_drivers/gan_driver/gan_gen4_parser.dart` | `handleStateEvent` del driver Gen4, di gan-web-bluetooth e smartcube-web-bluetooth |
| `lib/entities/kociemba_facelets.dart` | `toKociembaFacelets`, in `utils.ts` di gan-web-bluetooth |
| `lib/entities/cube_clock_fit.dart` | `linregress`, `cubeTimestampLinearFit` e `cubeTimestampCalcSkew`, in `utils.ts` di gan-web-bluetooth |

Il metodo di correzione dell'orologio del cubo (regressione lineare tra l'orologio del telefono e quello del cubo) è attribuito nel README di gan-web-bluetooth a Chen Shuang e a csTimer, che è distribuito con licenza GPLv3. In questo repository non c'è codice di csTimer: `cube_clock_fit.dart` deriva solo da gan-web-bluetooth, che è sotto licenza MIT.

### gan-web-bluetooth

Testo del file `LICENSE.txt` del repository https://github.com/afedotov/gan-web-bluetooth (versione 3.0.2):

```
MIT License

Copyright (c) Andy Fedotov, https://github.com/afedotov

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
```

### smartcube-web-bluetooth

Testo del file `LICENSE.txt` del repository https://github.com/poliva/smartcube-web-bluetooth, riportato anche in `test/fixtures/gan_i4/LICENSE-smartcube-web-bluetooth.txt`:

```
MIT License

Copyright (c) Pau Oliva, https://github.com/poliva
Copyright (c) Andy Fedotov, https://github.com/afedotov

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
```

## Dati di prova

Il file `test/fixtures/gan_i4/gan_i4_capture.json` è una registrazione di una sessione con un GAN i4 presa dal repository smartcube-web-bluetooth, con licenza MIT (si veda `test/fixtures/gan_i4/README.md`).

## Librerie usate dall'applicazione

Le librerie seguenti sono dichiarate in `pubspec.yaml` e si scaricano con `flutter pub get`: il loro codice non è incluso in questo repository. Le versioni sono quelle di `pubspec.lock` e le licenze sono state verificate sulle pagine dei pacchetti di pub.dev il 29/11/2026.

| Libreria | Versione | Licenza |
|---|---|---|
| `universal_ble` | 3.2.0 | BSD-3-Clause |
| `pointycastle` | 4.0.0 | MIT |
| `cuber` | 0.4.0 | MIT |
| `flutter_riverpod` | 3.4.3 | MIT |
| `wakelock_plus` | 1.8.2 | BSD-3-Clause |
| `sqflite` | 2.4.6 | BSD-2-Clause |
| `path` | 1.9.1 | BSD-3-Clause |
| `file_picker` | 13.4.1 | MIT |
| `sqflite_common_ffi` (solo test) | 2.4.6 | BSD-2-Clause |

Se l'applicazione compilata verrà distribuita, i testi completi di queste licenze dovranno accompagnarla (per esempio nella pagina delle licenze dell'app).