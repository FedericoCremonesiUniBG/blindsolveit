# BlindSolveIT

App Android realizzata con Flutter per imparare e allenarsi nel "blind solving" (risoluzione a occhi bendati) del cubo di Rubik. Instaura una connessione a uno "smart cube" GAN i4, registra le mosse via Bluetooth Low Energy durante la solve e analizza gli errori.

Progetto della tesi di laurea triennale in Ingegneria Informatica, Università degli Studi di Bergamo.

## Compatibilità

L'applicazione è stata sviluppata e collaudata solo con lo smart cube GAN i4 (protocollo Gen4) e con un telefono Samsung Galaxy S24 con Android 16 (API 36). Con altri modelli di cubo, anche della stessa marca, o con altre versioni di Android il funzionamento non è stato provato e non è garantito. Per usare un altro cubo servirebbe scrivere un nuovo driver in `lib/frameworks_drivers/`. Il progetto contiene solo la parte Android: non esiste una versione per iOS.

## Architettura

Il progetto segue le regole della Clean Architecture. Ogni strato è una cartella di `lib/`, con gli stessi nomi del Component Diagram:

- `entities/`: strato 1, il Domain Model.
- `use_cases/`: strato 2, la logica dell'applicazione. In `interfaces/` le interfacce che questo strato richiede agli strati esterni.
- `interface_adapters/`: strato 3. In `interfaces/` le interfacce richieste a Frameworks & Drivers, in `presenters/` i ViewModel.
- `frameworks_drivers/`: strato 4: driver GAN, database, dispositivo (device/: scambio di file e schermo acceso), renderer 3D, interfaccia utente. In `app/` il widget dell'app e il collegamento tra interfacce e implementazioni (provider Riverpod).

La cartella `test/` ripete la struttura di `lib/`.

### Regola delle dipendenze

Gli import vanno solo verso l'interno: `entities/` non importa nulla del progetto, `use_cases/` importa solo da `entities/`, `interface_adapters/` dai due strati interni, `frameworks_drivers/` da tutti. `entities/` e `use_cases/` sono Dart puro, senza Flutter né Riverpod.

## Convenzioni

- Nomi nel codice in inglese; le interfacce hanno il prefisso `I`, come nel diagramma.
- Commenti e messaggi dei commit in italiano. Il messaggio di un commit che realizza una card ne cita il numero (per esempio `#12`); i commit senza card (documentazione, README, licenze, strumenti e piccole correzioni) non lo citano.
- Testi dell'interfaccia in italiano, tutti in `frameworks_drivers/ui/app_strings.dart`: nessun testo visibile all'utente è scritto direttamente nei widget, così l'app si può tradurre facilmente in caso di necessità.
- Formattazione con `dart format`, controllo con `flutter analyze` (regole di `flutter_lints`).

## Avvio

Requisiti: Flutter 3.47.7 (stable), telefono Android con il debug USB attivo.

    flutter pub get
    flutter run
    flutter test

## Documentazione

La cartella `docs/` contiene i documenti del progetto: in `docs/architettura/requisiti/` i requisiti (`Requisiti_MoSCoW.docx`), in `docs/architettura/diagrammi/` i diagrammi UML (sorgente in `.puml` o `.drawio` e immagine in `.svg`) e in `docs/stato-dell-arte/` il catalogo delle fonti dello stato dell'arte (`Stato_arte.xlsx`).

## Licenze

BlindSolveIT è distribuita con tutti i diritti riservati (si veda `LICENSE`): il codice è consultabile, ma non può essere copiato, modificato né ridistribuito senza il permesso dell'autore. Parte del driver del GAN i4 e di `entities/` è tradotta in Dart da codice con licenza MIT di gan-web-bluetooth e smartcube-web-bluetooth: gli avvisi di copyright originali, l'elenco dei file e le licenze delle librerie usate sono in `THIRD_PARTY_NOTICES.md`.