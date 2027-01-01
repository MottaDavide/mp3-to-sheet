# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Progetto

Backend Python di **mp3-to-sheet**: registrazione di pianoforte solo → spartito PDF, tutto in locale su Windows (CPU), uso privato.
La fonte di verità su obiettivi, perimetro, scelte tecniche e roadmap è [docs/skills/PROJECT_BRIEF.md](docs/skills/PROJECT_BRIEF.md): leggila prima di iniziare un subtask.

Stato attuale: solo scaffolding (`uv`, Python 3.12, ruff/pytest/poe). Nessun codice applicativo ancora. Prossimo passo: subtask 1 (ingest audio + trascrizione).

## Comandi

Tutti da `backend/`, tramite `uv` + poethepoet:

```sh
uv sync                         # installa dipendenze
uv run poe check                # lint + format-check + test (come il pre-commit)
uv run poe lint [paths]         # ruff check
uv run poe fix [paths]          # ruff check --fix
uv run poe format [paths]       # ruff format
uv run poe test                 # pytest -q
uv run pytest path/test_x.py::test_nome   # singolo test
uv add <pkg>                    # nuova dipendenza (mai pip install)
```

Git hook in `../.githooks/pre-commit` (lint + format-check sui `.py` in stage sotto `backend/`, poi test). Attivazione: `git config core.hooksPath .githooks`.

## Architettura prevista (pipeline a cascata)

1. **Audio → note**: ffmpeg decodifica a mono; Transkun V2 (pre-addestrato, MIT) produce MIDI di performance con velocity e pedale. Unico componente non in-house: tenerlo dietro un'interfaccia sostituibile (riserva: Kong/ByteDance).
2. **Analisi musicale** (in-house): tempo, beat, downbeat, metro, tonalità (Krumhansl–Kessler/Temperley), ognuno con confidenza.
3. **Quantizzazione → modello di partitura** (in-house, cuore del progetto): HMM/Viterbi o DP sui valori di nota, legature, split mani, spelling alterazioni → MusicXML via music21.
4. **Dinamiche e pedale** (in-house) + rendering PDF con Verovio (MuseScore CLI come alternativa, solo come processo esterno).
5. **API locale + frontend minimo** (frontend in `../frontend/`).

Ogni stadio salva artefatti intermedi ispezionabili (MIDI, MusicXML). Errore più grave da evitare: errore di tempo di un'ottava (crome ↔ semicrome su tutto il brano).

Dati in `data/` (es. `data/records/01-sample.wav`, 25 s, 48 kHz): registrazioni private, restano in locale, mai modificare gli originali.

Nota: in `pyproject.toml` la dipendenza `ffmpeg` è un pacchetto PyPI, non il binario ffmpeg (che va installato a parte sul sistema).

## Modo di lavorare

- **Spezza i problemi** in passi piccoli e verificabili (i subtask del brief hanno già sotto-task). Se vengono chieste più task indipendenti, usa **sub-agent in parallelo**, ognuno su un proprio git worktree (see [../CLAUDE.md](../CLAUDE.md)).
- **Meno è meglio**: la soluzione più semplice che funziona, nessuna astrazione o configurabilità non richiesta, niente over-engineering.
- **Tieni aggiornati** questo file e `docs/skills/PROJECT_BRIEF.md` man mano che emergono scoperte, decisioni, risultati di gate o nuovi riferimenti allo stato dell'arte (es. stato dei subtask, comandi nuovi, moduli creati, metriche misurate).
