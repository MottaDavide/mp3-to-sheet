# PROJECT BRIEF — mp3-to-sheet (audio di pianoforte → spartito PDF)

> **Stato:** bozza di kickoff (discovery), 2027-01-01. Non è un impegno implementativo. **Rev. 2:** integrate le risposte dell'utente a Q1–Q4.
> **Fonti:**
> 1. Richiesta dell'utente in chat (`/kickoff`) e sue risposte a Q1–Q4.
> 2. Report di ricerca sullo stato dell'arte prodotto da un subagent (web, gennaio 2027), non salvato come file.
> 3. Ispezione della cartella di progetto:
>    - `backend/` è un progetto `uv` con Python 3.12 (`.python-version`, `pyproject.toml`), dipendenze di sviluppo ruff, pytest e poe, nessuna dipendenza applicativa;
>    - `frontend/` vuota;
>    - ffmpeg, LilyPond e MuseScore assenti.
> 4. `backend/data/records/01-sample.wav`: letta solo l'intestazione (25,4 s, stereo, 48 kHz, 24 bit). Contenuto audio non ancora analizzato.
>
> **Legenda:**
> - **[F]** fatto (dichiarato dall'utente o osservato).
> - **[L]** dato di letteratura riportato dal subagent, non riverificato qui riga per riga.
> - **[I]** ipotesi o giudizio.

---

## Sintesi decisionale

- **Cosa costruiamo:** una pipeline locale a cascata:
  - audio → note suonate (MIDI di performance con velocity e pedale)
  - → analisi musicale (battiti, metro, tonalità)
  - → quantizzazione in notazione (crome, semicrome, mani, alterazioni, dinamiche, pedale)
  - → MusicXML → PDF.

  Un backend Python è la priorità; il frontend è minimo, su localhost.
- **Fatto in casa:** tutto ciò che trasforma le note suonate in spartito (ritmo, metro, tonalità, mani, dinamiche, pedale, impaginazione del modello di partitura). È anche il punto che, secondo la letteratura, determina la qualità finale.
- **Non fatto in casa (per il pilot):**
  - la trascrizione acustica delle note, tramite un modello pre-addestrato open source (Transkun V2, MIT);
  - la decodifica audio (ffmpeg);
  - il rendering PDF (Verovio oppure MuseScore CLI).

  Costruire in casa il riconoscimento polifonico dall'audio (DSP puro) produrrebbe spartiti inutilizzabili. Addestrare un modello proprio richiede GPU per giorni e dataset non commerciali [L/I].
- **Cosa non promettiamo:**
  - dinamiche assolute (solo relative al brano);
  - scelta 2/4 vs 4/4 sempre "corretta": in parte è una convenzione editoriale, non recuperabile dall'audio [L];
  - qualità da editore su registrazioni amatoriali.
- **Risposte dell'utente (rev. 2):**
  - uso privato, quindi le licenze non commerciali (MAESTRO, ASAP) sono utilizzabili;
  - registrazioni col telefono su pianoforte verticale domestico, repertorio classico e pop;
  - criterio: spartito leggibile e suonabile, giudicato da una persona;
  - dati in `backend/data`.
- **Conseguenza principale:** le registrazioni reali sono **fuori dal dominio** su cui i modelli sono stati addestrati e valutati (MAESTRO: pianoforte a coda da concerto, microfoni professionali). Il subtask 1 e il suo gate diventano il rischio numero uno del pilot.
- **Decisione richiesta all'utente:** approvare la pipeline a cascata e il perimetro del pilot (sezione 3). Aggiungere altre registrazioni di prova se possibile (vedi Q4 in sezione 11).

---

## 1. Contesto e decisione desiderata

- **[F] Utente:** una persona che vuole ottenere uno spartito per pianoforte in PDF da una registrazione di pianoforte (MP3 o altro formato). **Uso privato.**
- **[F] Sorgente tipica:** pianoforte verticale domestico, registrato con il telefono. Repertorio classico e pop.
- **[F] Esecuzione:** per ora solo in locale, sul computer dell'utente (Windows 11).
- **[F] Preferenza esplicita:** fare il più possibile in casa, con il minor numero di plugin o servizi esterni.
- **[F] Processo attuale:** non documentato. **[I]** Si presume trascrizione manuale oppure nessuna trascrizione.
- **Esito voluto:** caricare un file audio e ricevere un PDF leggibile, con note, ritmo (distinguendo crome e semicrome), tonalità e armatura, metro, pedale e dinamiche (p, f, ff…).
- **Decisione che il pilot deve abilitare:** capire se l'approccio a cascata produce spartiti abbastanza buoni da giustificare l'investimento sulle fasi successive, e dove concentrare lo sforzo. **[I]** Il punto critico atteso è la quantizzazione ritmica.

## 2. Obiettivo e criteri di successo

**Obiettivo del pilot:** un comando locale (e poi un'API) che riceve un file audio di pianoforte solo e produce un PDF con:

- due pentagrammi (chiave di violino e di basso);
- armatura di chiave e indicazione di tempo;
- stanghette di battuta;
- figure ritmiche fino alla semicroma (più le terzine, se il pilot regge);
- segni di pedale;
- dinamiche relative.

**KPI di business [F]:** lo spartito deve essere **leggibile e suonabile**, giudicato da una persona. Non è richiesta la fedeltà all'edizione originale.

**[I] Proposta operativa:** per ogni brano, l'utente risponde a tre domande:
1. lo spartito si legge senza fatica?
2. suonandolo, si riconosce il brano?
3. quante battute vanno corrette a mano (stima)?

Le soglie si fissano dopo la baseline. **Nessuna soglia è fissata ora.**

**[I] Conseguenza sulla valutazione:** le metriche automatiche servono a *diagnosticare* i singoli stadi, ma la decisione finale è il giudizio umano. Uno spartito con un metro o una suddivisione diversi dall'edizione originale, ma leggibile, conta come successo.

**Metriche tecniche (standard in letteratura) [L]:**

| Stadio | Metrica | Riferimento di letteratura (su dati puliti) |
|---|---|---|
| Trascrizione note | F1 di nota mir_eval: onset, onset+offset, +velocity | Transkun V2 su MAESTRO: nota+offset ≈ 93,5 |
| Pedale | F1 del pedale (attivazione, onset+offset) | Transkun V2: attivazione ≈ 95,4 |
| Beat e downbeat | F1 di beat e downbeat (±70 ms) | Beat This! su ASAP: ≈ 76 / 61, inferiori con altri split |
| Tonalità | Accuratezza della tonalità globale | Profili K-S/Temperley: ≈ 79–84% sul classico |
| Notazione | MUSTER E_avg (più basso è meglio) e, in particolare, l'errore di onset | Vedi sotto |

Valori MUSTER E_avg di riferimento:
- import MIDI di MuseScore: 23,35;
- HMM di Nakamura: 13,95;
- transformer di Beyer & Dai: 11,30.

**[I]** Le soglie di accettazione vanno fissate *dopo* aver misurato la baseline sui brani di test. I numeri sopra valgono su dati da concerto (MAESTRO e ASAP), con performance MIDI vera e non trascritta: su registrazioni reali ci si aspetta un calo.

## 3. Perimetro e non-obiettivi

**Dentro il pilot:**
- pianoforte solo (verticale domestico registrato col telefono come caso principale);
- repertorio classico e pop [F];
- file audio di pochi minuti (vedi assunzione A3);
- input in MP3, WAV, FLAC, M4A (decodificati da ffmpeg);
- output: PDF, più MusicXML e MIDI come artefatti intermedi ispezionabili;
- esecuzione su CPU, in locale;
- backend prima, frontend minimo dopo.

**Fuori dal pilot (non-obiettivi):**
- altri strumenti, pianoforte con voce o accompagnamento, separazione di sorgenti;
- streaming o tempo reale;
- deploy su cloud e multiutente;
- addestramento di modelli propri;
- uso commerciale (escluso: uso privato [F]);
- notazioni avanzate:
  - abbellimenti (trilli, acciaccature);
  - diteggiatura;
  - articolazioni (staccato, legato e fraseggio);
  - cambi di metro e di tonalità a metà brano;
  - più di due voci per pentagramma;
  - indicazioni agogiche (rit., accel.).

**[I]** Sono candidati per una fase 2.

## 4. Formulazione tecnica

- **Unità di analisi:** un brano, cioè un file audio, elaborato in batch. Unità intermedie:
  - eventi nota (altezza, onset, offset, velocity) ed eventi pedale;
  - beat, battute e note quantizzate;
  - elementi di partitura.
- **Input disponibili:** solo il segnale audio. Nessun metadato (tempo, tonalità, metro) è garantito.
- **Target:**
  - trascrizione e analisi: problemi di stima, senza addestramento nel pilot;
  - notazione: un problema di inferenza strutturata (scegliere le figure ritmiche e il metro più plausibili dato il tempo stimato).
- **Vincoli:**
  - CPU locale su Windows;
  - preferenza in-house;
  - licenze compatibili (vedi sezione 8);
  - **[I]** tempo di elaborazione tollerabile di alcuni minuti per minuto di audio. Stima non misurata: circa 1–3 minuti per minuto di audio [L/I].
- **Costo degli errori:**
  - *errore di tempo di un'ottava* (metà o doppio): tutte le crome diventano semicrome o viceversa, cioè un errore sistematico su tutto lo spartito. È il più grave;
  - *note spurie o mancanti*: costo locale;
  - *dinamiche sbagliate*: costo basso.

## 5. Inventario dati e lacune

| Dato | Stato | Uso | Licenza / note |
|---|---|---|---|
| Registrazioni dell'utente | **1 file presente** [F]: `backend/data/records/01-sample.wav` (25,4 s, stereo, 48 kHz, 24 bit). Nessuno spartito di riferimento trovato | Test reale e giudizio di leggibilità | Private, restano in locale |
| MAESTRO v3 (audio + MIDI allineato + pedale, ≈ 200 h) | Desiderabile, scaricabile | Valutare la trascrizione | CC BY-NC-SA 4.0 (non commerciale) [L] |
| ASAP (spartiti + performance allineate, annotazioni di beat, downbeat, metro e tonalità; 519 con audio via MAESTRO) | Desiderabile, scaricabile | Valutare beat, metro, tonalità e notazione: è il dataset chiave | CC BY-NC-SA 4.0 [L] |
| ATEPP | Opzionale | Test su un dominio più ampio | CC BY 4.0 [L] |
| Pesi di Transkun V2 | Scaricabili via pip | Trascrizione | MIT [L]. Il checkpoint di default ha un protocollo sui pedali diverso dal paper: leggere il README |

**Lacune:**
- **una sola registrazione reale**, di 25 s, senza spartito: è sufficiente per un test di fumo (smoke test), non per valutare la qualità;
- **dominio delle registrazioni:** verticale domestico e telefono [F], mentre MAESTRO e ASAP sono pianoforti a coda da concerto con microfoni professionali. Le metriche di letteratura vanno lette come limite superiore;
- **pop:** ASAP è solo classico. Per il pop non abbiamo un riferimento con spartito. **[I]** Il pop vale solo con giudizio umano, oppure con brani di cui l'utente possiede lo spartito;
- **[I] Mini test set proposto (5–10 brani):**
  - 3–5 estratti ASAP/MAESTRO, per misurare gli stadi con ground truth;
  - 3–5 registrazioni dell'utente (classico e pop), per il giudizio umano. Idealmente almeno una registrata suonando da uno spartito posseduto, così da avere un riferimento;
- **[I]** Per stimare la perdita dovuta al dominio, in seguito si può simulare: prendere estratti MAESTRO e degradarli (compressione, riverbero, filtro da telefono), senza toccare i dati originali.

## 6. Opzioni e approccio raccomandato

**Stadio A — audio → note (trascrizione)**

| Opzione | Pro | Contro |
|---|---|---|
| Deterministica in-house (CQT, peak picking, NMF) | Nessuna dipendenza | F1 polifonico attesa molto sotto i modelli neurali; pYIN è solo monofonico [L/I] |
| **Modello pre-addestrato: Transkun V2** (raccomandato) | Stato dell'arte, MIT, CPU, pedale e velocity [L] | Dipendenza PyTorch; calo fuori dominio (OOD) |
| Riserva: Kong/ByteDance | MIT, pedale | Pin a versioni vecchie, non testato su Windows [L] |
| Addestrare un modello proprio | Pieno controllo | GPU per giorni, dati non commerciali: escluso dal pilot |

**Stadio B — tempo, metro e tonalità**
- **Raccomandato: in-house sulle note trascritte.**
  - Tempogramma o autocorrelazione degli onset, pesati per la velocity.
  - Test di ipotesi sul metro (2/4, 3/4, 4/4, 6/8) in base alla periodicità degli accenti.
  - Tonalità con profili Krumhansl–Kessler o Temperley sull'istogramma delle classi di altezza. È banale, spiegabile e comparabile alla letteratura [L/I].
- **Controllo incrociato opzionale:** Beat This! (MIT) sull'audio. madmom è scartato: modelli non commerciali e problemi di installazione [L].

**Stadio C — note suonate → notazione (cuore del progetto)**

| Opzione | Giudizio |
|---|---|
| Euristica semplice (snap a griglia fissa, split delle mani al Do centrale) | Baseline da battere, comparabile all'import MIDI di MuseScore |
| **In-house raccomandato: quantizzazione probabilistica (HMM/Viterbi o programmazione dinamica su valori di nota, stile Nakamura)** | Poi legature di valore tra battiti e battute, split delle mani per altezza e continuità, spelling delle alterazioni guidato dalla tonalità. Interpretabile e con licenza pulita. In letteratura l'approccio HMM è il migliore tra i non-neurali [L] |
| PM2S (MIT) | Neurale, ma in letteratura sotto l'HMM sull'onset [L]. Utile solo come confronto |
| Transformer (Beyer & Dai, DuET) o end-to-end (Rubato) | Migliori in ricerca, ma licenze non dichiarate o non commerciali, pesi non sempre disponibili, non pronti per un pilot [L]. Da rivalutare in fase 2 |

**Stadio D — dinamiche e pedale: in-house.**
- *Dinamiche:* velocity lisciata per frase o battuta, normalizzata sul brano, mappata a p, mp, mf, f, ff per quantili relativi con isteresi. Forcelle (crescendo/diminuendo) quando la pendenza è sostenuta.
- *Pedale:* eventi pedale quantizzati al beat, fusione dei gap brevi, segni "Ped." e di rilascio.
- In letteratura non esiste una mappatura standard da velocity a dinamica [L].

**Stadio E — partitura → PDF.**
- Modello di partitura interno → MusicXML (music21, BSD-3).
- PDF: **Verovio** (LGPL, installabile con pip, produce SVG; PDF con un passaggio SVG→PDF) come opzione più autocontenuta, in linea con "meno plugin possibile". In alternativa **MuseScore 4 CLI** (GPL, applicazione esterna da circa 500 MB, impaginazione migliore), invocato come processo separato.
- Verovio serve anche per l'anteprima nel frontend.

**Perché questa scelta:** è la soluzione più semplice che funziona.
- Usa un solo modello pre-addestrato, dove l'in-house non è realistico.
- Concentra lo sforzo interno dove la qualità si decide davvero (lo stadio C) e dove le soluzioni pronte hanno licenze poco chiare.

## 7. Baseline e piano di valutazione

- **Baseline per stadio:**
  - trascrizione: confronto Transkun e Kong sullo stesso set;
  - notazione: euristica semplice (griglia fissa e Do centrale) contro quantizzazione probabilistica;
  - riferimento esterno opzionale: import MIDI di MuseScore sullo stesso MIDI.
- **Test set:**
  - **[I]** 5–10 brani, oppure estratti di 30–90 secondi, da ASAP con audio MAESTRO: spartito e annotazioni di beat e metro disponibili;
  - più alcune registrazioni dell'utente, senza ground truth, valutate a giudizio umano.

  Si scelgono brani con tempi, metri (2/4, 3/4, 4/4) e densità ritmica (crome e semicrome) diversi.
- **Protocollo:**
  - metriche per stadio (sezione 2) sui brani con riferimento;
  - valutazione **doppia**:
    - (a) notazione calcolata sul MIDI *vero* di ASAP, per isolare gli errori dello stadio C;
    - (b) notazione sul MIDI *trascritto*, per misurare gli errori composti.
  - Giudizio umano di leggibilità sul PDF finale.
- **Metrica di notazione:** MUSTER se lo strumento è disponibile localmente. Altrimenti una versione semplificata costruita in casa: accuratezza dei valori di nota e della posizione nella battuta, dopo l'allineamento con lo spartito. **[I]** Da decidere nel subtask 3.
- Nessun addestramento nel pilot, quindi nessun rischio di leakage tra train e test. Se in futuro si regolano dei parametri (ad esempio pesi dell'HMM o soglie delle dinamiche), si tengono separati i brani usati per la regolazione da quelli usati per il test.

## 8. Vincoli, rischi e privacy

- **Ambiente:**
  - **[F]** Il backend usa già un ambiente `uv` con Python 3.12: il rischio di incompatibilità di Python 3.14 con PyTorch è superato.
  - **[I]** Resta da verificare nel subtask 1 che Transkun e le sue dipendenze si installino su Windows con Python 3.12.
  - **[F]** ffmpeg assente: va installato (binario esterno, ma standard).
- **Licenze** [L]:
  - Transkun, Beat This!, PM2S: MIT.
  - music21: BSD-3.
  - Verovio: LGPL-3.
  - MuseScore e LilyPond: GPL-3, da usare solo come processi esterni.
  - MAESTRO e ASAP: **non commerciali**. Compatibili con l'uso privato confermato [F]. Da rivedere se in futuro il progetto diventasse commerciale.
- **Privacy:** le registrazioni restano sul computer; nessun servizio cloud.
- **Rischi principali:**
  - quantizzazione ritmica e metro;
  - calo di qualità della trascrizione su registrazioni reali;
  - leggibilità (voci, legature di valore, gruppi);
  - frizione di installazione su Windows.

## 9. Casi limite (i più critici; registro completo con `/edge-cases`)

1. **Rubato o cambi di tempo:** la griglia dei battiti deriva e le figure ritmiche si deformano (terzine spurie, legature di valore assurde). *[inferito, letteratura]*
2. **Errore di tempo di un'ottava** (metà o doppio): tutte le crome diventano semicrome o viceversa, e lo spartito resta "plausibile". Errore silenzioso e sistematico. *[inferito, letteratura]*
3. **Registrazione fuori dominio** (verticale, telefono, riverbero della stanza, accordatura non perfetta, rumore di fondo): note spurie o mancanti, pedale falso; le metriche MAESTRO non valgono più. *[dominio confermato dall'utente; effetto inferito dalla letteratura]*. È il **caso principale**, non un caso limite.
4. **Pedale tenuto a lungo:** gli offset si allungano e le durate delle note risultano gonfiate (semiminime al posto di crome), con pause mancanti. *[inferito]*
5. **Pop con sincopi e swing:** molte note in controtempo o con ritmo "swingato" generano legature di valore a catena e terzine spurie, rendendo lo spartito poco leggibile anche se il ritmo è tecnicamente corretto. *[inferito]*. L'ambiguità del metro (2/4 vs 4/4) pesa meno, perché il KPI è la leggibilità e non la fedeltà all'edizione.

## 10. Roadmap: subtask, dipendenze, deliverable

Cinque subtask autoconsistenti, in ordine cronologico. Ognuno produce un artefatto verificabile da solo.

- **Dimensioni:** relative (S, M, L).
- **Cancelli decisionali (gate):** indicati con ⛳.
- **Fasi:**
  - subtask 1–2: discovery e baseline;
  - subtask 3–4: cuore in-house;
  - subtask 5: interfaccia.

### Subtask 1 — Ambiente, ingest audio e trascrizione in note (dimensione M)

- **Problema:** trasformare qualsiasi file audio di pianoforte in eventi nota (altezza, inizio, fine, velocity) ed eventi pedale, salvati come MIDI di performance. È la materia prima di tutto il resto.
- **Requisiti:**
  - gira in locale su CPU su Windows;
  - accetta MP3, WAV, FLAC e M4A;
  - produce MIDI e un riepilogo (numero di note, estensione, durata, tempo di elaborazione);
  - ambiente Python riproducibile.
  - *Criterio di accettazione:* su 3–5 estratti MAESTRO o ASAP, F1 di nota e pedale misurate e annotate. Su `01-sample.wav` e sulle altre registrazioni dell'utente (verticale, telefono), il MIDI riascoltato risulta riconoscibile al giudizio dell'utente. Tempo per minuto di audio misurato.
  - *Deliverable extra:* mini test set con i file di riferimento, riusato da tutti i subtask.
- **Soluzione:**
  - decodifica con ffmpeg a mono con frequenza di campionamento fissa;
  - trascrizione con Transkun V2, confrontato con Kong sugli stessi estratti;
  - un piccolo modulo di valutazione interno basato sulle metriche standard;
  - il modello di trascrizione è l'unico componente "non in casa" ed è isolato dietro un'interfaccia sostituibile.
- **Dipendenze:** nessuna a monte. Blocca tutti gli altri subtask. ⛳ *Gate (il più importante del pilot, visto il dominio verticale + telefono):* se la qualità sulle registrazioni dell'utente è inaccettabile, prima di investire sul subtask 3 si valutano in quest'ordine:
  1. confronto Transkun vs Kong;
  2. pre-elaborazione audio in-house (mono, normalizzazione, filtro passa-alto per il rumore);
  3. indicazioni pratiche di registrazione (telefono vicino al pianoforte, stanza silenziosa);
  4. solo come ultima opzione, un adattamento del modello (fuori dal pilot).

### Subtask 2 — Analisi musicale: tempo, battiti, metro, tonalità e scala (dimensione M)

- **Problema:** dare uno scheletro temporale e armonico alle note: dove cadono i battiti e le battute, il metro (2/4, 3/4, 4/4…) e la tonalità con la sua scala e armatura.
- **Requisiti:**
  - lavora sul MIDI del subtask 1;
  - restituisce tempo (anche variabile), griglia dei battiti, downbeat, metro, tonalità e modo, con un indice di confidenza per ciascuno;
  - in-house.
  - *Criterio di accettazione:* sui brani ASAP, F1 di beat e downbeat, accuratezza del metro e della tonalità misurate contro le annotazioni. Errori di tempo di un'ottava contati esplicitamente.
- **Soluzione:**
  - stima del tempo con tempogramma o autocorrelazione degli onset pesati per la velocity;
  - tracking dei battiti con programmazione dinamica;
  - scelta del metro per test di ipotesi sulla periodicità degli accenti;
  - tonalità con profili Krumhansl–Kessler o Temperley;
  - Beat This! solo come controllo incrociato opzionale sull'audio.
- **Dipendenze:** richiede il subtask 1. Il subtask 3 dipende dalla qualità della griglia: è il punto in cui un errore di tempo di un'ottava diventa un errore crome/semicrome. ⛳ *Gate:* se il beat tracking in-house è molto sotto Beat This!, si adotta quest'ultimo come sorgente primaria.

### Subtask 3 — Quantizzazione ritmica e modello di partitura (dimensione L; il più importante)

- **Problema:** convertire note suonate con timing umano in notazione: figure ritmiche (semiminime, crome, semicrome, eventualmente terzine), pause, legature di valore tra battiti e battute, divisione tra mano destra e sinistra, alterazioni scritte correttamente (diesis o bemolle).
- **Requisiti:**
  - in-house;
  - deterministico e spiegabile;
  - produce un modello di partitura interno e un MusicXML valido, apribile da un editor di partiture;
  - risoluzione minima: semicroma.
  - *Criterio di accettazione:* sul MIDI *vero* di ASAP e poi su quello trascritto, la metrica di notazione (MUSTER o la versione semplificata interna) batte la baseline euristica (griglia fissa e Do centrale). Lo spartito di almeno alcuni brani è giudicato leggibile dall'utente.
- **Soluzione:**
  - quantizzazione probabilistica degli onset e delle durate rispetto alla griglia del subtask 2 (HMM/Viterbi o programmazione dinamica su valori di nota con preferenza per le figure semplici, stile Nakamura);
  - legature di valore e pause generate dalla struttura di battuta;
  - split delle mani con programmazione dinamica su altezza e continuità;
  - spelling delle alterazioni guidato dalla tonalità;
  - esportazione in MusicXML con music21.
  - *Sotto-task interni eseguibili separatamente:* (3a) quantizzazione, (3b) mani e voci, (3c) spelling ed export.
- **Dipendenze:** richiede i subtask 1 e 2. Il subtask 4 aggiunge segni sopra questo modello. ⛳ *Gate:* i risultati indicano se in fase 2 conviene valutare un modello neurale (Beyer & Dai, DuET, licenze da verificare).

### Subtask 4 — Segni espressivi e rendering PDF, pipeline end-to-end da CLI (dimensione M)

- **Problema:** aggiungere dinamiche (p, mf, f, ff, forcelle) e pedale allo spartito, poi produrre il PDF finale. Collega tutti gli stadi in un unico comando da audio a PDF.
- **Requisiti:**
  - dinamiche relative al brano, con pochi cambi e niente segni ogni nota;
  - pedale allineato ai battiti;
  - PDF A4 su due pentagrammi con armatura, metro e numeri di battuta;
  - un solo comando locale, che salva anche i file intermedi (MIDI e MusicXML) per il debug.
  - *Criterio di accettazione:* per ogni brano del test set, il comando produce un PDF senza intervento manuale. Dinamiche e pedale sono presenti e plausibili al giudizio dell'utente. Il tempo totale è misurato.
- **Soluzione:**
  - velocity lisciata e normalizzata → dinamiche per quantili con isteresi, forcelle su pendenze sostenute;
  - pedale quantizzato dagli eventi del subtask 1;
  - MusicXML → PDF con Verovio (SVG→PDF), oppure MuseScore CLI se l'impaginazione è insufficiente (decisione A4 in sezione 11).
- **Dipendenze:** richiede il subtask 3 (e gli eventi pedale e velocity del subtask 1). Sblocca il subtask 5. ⛳ *Gate:* **fine del pilot backend**, con revisione dei risultati insieme all'utente.

### Subtask 5 — API backend locale e frontend minimo (dimensione S/M)

- **Problema:** rendere la pipeline usabile senza terminale: caricamento del file, stato di avanzamento, anteprima e download del PDF.
- **Requisiti:**
  - solo localhost;
  - l'elaborazione (minuti) non blocca l'interfaccia;
  - errori comprensibili (formato non supportato, audio troppo lungo);
  - i file restano sul computer.
  - *Criterio di accettazione:* dal browser, caricando un file del test set, si ottiene lo stesso PDF della CLI, con anteprima e download.
- **Soluzione:**
  - piccola API HTTP locale nel backend, con job asincroni e polling dello stato;
  - pagina web essenziale: upload, barra di stato, anteprima dello spartito via Verovio, download di PDF, MusicXML e MIDI;
  - **[I]** framework da scegliere nel subtask stesso, privilegiando il minimo di dipendenze.
- **Dipendenze:** richiede il subtask 4. Nessuno dipende dal subtask 5, quindi si può rimandare o ridurre senza impatto sul backend.

**Catena:** 1 → 2 → 3 → 4 → 5. Il mini test set del subtask 1 è condiviso da tutti.

## 11. Assunzioni, domande aperte e prossima azione

| ID | Tipo | Voce | Cosa cambierebbe |
|---|---|---|---|
| A1 | Assunzione | Pianoforte solo, senza voce né altri strumenti | Se falso, serve separazione di sorgenti e il perimetro cresce molto |
| A2 | ~~Assunzione~~ **Confermato** | Uso privato e non commerciale [F] | Se diventasse commerciale: niente MAESTRO e ASAP oltre la valutazione interna, licenze da riverificare |
| A3 | Assunzione | Brani di pochi minuti, un solo metro e una sola tonalità | Cambi di metro o tonalità spostano parte del lavoro dalla fase 2 al subtask 2 e 3 |
| A4 | Assunzione | Binari esterni accettati: ffmpeg obbligatorio; Verovio preferito a MuseScore | Se MuseScore non è accettabile, l'impaginazione PDF dipende solo da Verovio |
| Q1 | **Risolta** | Uso commerciale? → No, uso privato | Licenze non commerciali utilizzabili |
| Q2 | **Risolta** | Repertorio e registrazioni? → Verticale domestico, telefono; classico e pop | Dominio fuori distribuzione: il gate del subtask 1 diventa critico; il pop non ha un riferimento in ASAP |
| Q3 | **Risolta** | Criterio? → Leggibile e suonabile, giudizio umano | KPI umano; le metriche automatiche servono solo per la diagnosi |
| Q4 | **Parziale** | Registrazioni di prova? → Presente 1 file (25 s), senza spartito | Servono altre 3–5 registrazioni (classico e pop), possibilmente di brani di cui l'utente ha lo spartito. Con un solo file il pilot è un test di fumo, non una valutazione |
| B1 | Blocker (leggero) | ffmpeg non installato. (Python risolto: il backend usa già 3.12 via `uv`) | Si risolve nel subtask 1 installando ffmpeg (serve l'approvazione dell'utente). Per i WAV non serve: il pilot può partire da `01-sample.wav` anche senza ffmpeg |

**Prossima azione raccomandata:** avviare il **subtask 1** (dipendenze nel progetto `uv` del backend, Transkun, ffmpeg per i formati compressi) usando `01-sample.wav` come primo test, e intanto completare il mini test set con altre registrazioni dell'utente e alcuni estratti ASAP/MAESTRO. Quando ci sono i primi MIDI trascritti, eseguire `/eda` su note e pedale (distribuzioni di velocity, durate e densità) per tarare i subtask 2–4. Eseguire `/edge-cases` per il registro completo dei casi limite prima del subtask 3.
