# NotchHub

App per macOS che trasforma il **notch del MacBook** (o la parte alta dello schermo sui Mac senza notch) in un hub espandibile: basta avvicinare il cursore e un pannello nero si apre con animazione.

Funzioni incluse:

- **Media** — controlli di riproduzione (play/pausa, traccia precedente/successiva) per qualsiasi app (Spotify, Apple Music, browser…)
- **Calendario** — eventi di oggi
- **Tray file** — trascina file nel pannello e restano a disposizione; invio via **AirDrop**; drag-out per recuperarli
- **Note e to-do** — promemoria veloci persistenti
- **Timer** — Pomodoro 5/10/25 min
- **Sistema** — slider volume e luminosità, **tema chiaro**, **dimensioni del pannello regolabili**, **specchietto webcam**
- **Scorciatoie** — barra in fondo con le tue Scorciatoie di macOS (`shortcuts run`)
- Avvio automatico all'accesso del Mac (Login Item) + icona nella menu bar, niente icona nel Dock

Requisiti: **macOS 14 (Sonoma) o successivo**, Mac con o senza notch. Nessuna dipendenza esterna: solo framework di sistema.

> Nota legale: questo è un progetto originale sviluppato da zero. Non è affiliato a NotchNook e non ne contiene codice, asset o marchio.

## Installazione (senza programmare)

1. Scarica il codice: in questa pagina clicca il pulsante verde **Code → Download ZIP**, poi decomprimi.
2. Apri **Xcode** sul tuo Mac (se non ce l'hai: App Store → cerca "Xcode" → Installa).
3. In Xcode: **File → New → Project… → macOS → App**. Nome: `NotchHub`, Interface: **SwiftUI**, Language: **Swift**. Nella schermata successiva scegli come destinazione il tuo Mac e in "Minimum Deployments" lascia **macOS 14.0** (o superiore).
4. Nel pannello di sinistra (navigatore), elimina il file `ContentView.swift` e svuota il file `NotchHubApp.swift` del template.
5. Trascina dentro il progetto (nel navigatore di sinistra, a livello del nome progetto) tutti i file `.swift` che trovi in `Sources/NotchHub/` di questo archivio. Quando appare la finestra di copia, spunta **"Copy items if needed"** e il target `NotchHub`.
6. Apri il file `Info.plist` del progetto (cliccalo nel navigatore) e incolla dentro il contenuto del file `Info.plist` che trovi nella root di questo archivio (puoi copiare tutto il blocco `<dict>…</dict>`).
7. Seleziona il progetto in alto a sinistra → tab **Signing & Capabilities** → in "Signing" scegli **Sign to Run Locally**; poi togli la spunta da **App Sandbox** (deve essere disattivato).
8. Premi **Cmd+R** (o il tasto ▶): Xcode compila e avvia l'app.
9. Se macOS mostra l'avviso "app scaricata da Internet", fai **clic destro sull'app → Apri** e conferma. Al primo uso concedi i permessi richiesti (Calendario, Fotocamera). Per l'avvio automatico, quando appare la richiesta, clicca **Consenti** oppure vai in **Impostazioni di Sistema → Generali → Elementi di accesso** e attiva NotchHub.

Fatto: vedrai un'icona nella menu bar in alto a destra e la barra nera in alto al centro dello schermo. Avvicina il mouse per aprire il pannello.

## Struttura del codice

```
Sources/NotchHub/
├── NotchHubApp.swift            # avvio, login item, icona menu bar (NSStatusItem)
├── NotchWindowController.swift  # finestra "notch": hover, animazioni spring, dimensioni
├── HubView.swift                # pannello espanso: tab + barra scorciatoie
├── MediaStore.swift             # controlli media via MediaRemote
├── CalendarStore.swift          # eventi di oggi via EventKit
├── Tabs.swift                   # tray file + AirDrop, note/to-do, timer, scorciatoie
└── SystemTab.swift              # volume, luminosità, tema, dimensioni pannello, webcam
Info.plist                       # chiavi da incollare nel Info.plist del progetto Xcode
```

## Avvertenze

- I controlli media usano il framework privato `MediaRemote` di macOS (funziona solo distribuendo l'app fuori dall'App Store, come questa). Se Apple lo cambiasse in futuro, quella sezione va sostituita con `MPMusicPlayerController`.
- Volume e luminosità usano `osascript` e IOKit; la luminosità agisce sul display principale.
