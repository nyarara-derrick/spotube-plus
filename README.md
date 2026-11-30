<div align="center">

<img src="assets/branding/mockups/spotube-plus-overview.png" alt="Spotube Plus Midnight Green concept overview" width="100%">

# Spotube Plus

### More than music. A more personal media experience.

**Spotube Plus** is an independent development project based on the open-source Spotube codebase. Its goal is to evolve the familiar music-player experience with a refined interface and a broader media experience.

[Repository](https://github.com/nyarara-derrick/spotube-plus) · [Development branch](https://github.com/nyarara-derrick/spotube-plus/tree/spotube-plus-development)

</div>

---

## Design direction: Midnight Green

Spotube Plus uses a Midnight Green visual identity:

- Deep graphite and near-black surfaces.
- Emerald accents and restrained glow effects.
- Rounded media cards and consistent spacing.
- Clear typography and a calmer, more focused player experience.
- Responsive layouts for different screen sizes.

The images in this README are **design mockups**. They communicate the intended visual direction and are not screenshots of a finished application. Some screens and features shown are planned concepts.

## Design concepts

### Desktop and mobile direction

<img src="assets/branding/mockups/spotube-plus-desktop-mobile-concepts.png" alt="Spotube Plus desktop and mobile interface concept" width="100%">

### Feature concepts

<img src="assets/branding/mockups/spotube-plus-feature-concepts.png" alt="Spotube Plus music, podcast, audiobook, video and appearance concepts" width="100%">

## Project status

Spotube Plus is actively being developed. The project preserves the existing Spotube foundation while introducing its own interface and media features.

### Implemented in the development branch

- Midnight Green theme foundation and Emerald identity accent.
- Appearance settings for accent selection and interface density.
- Refined shared cards, media lists, Home, Search, Library, album and playlist presentation.
- Refined player and Now Playing layouts.
- Responsive navigation and player breakpoint adjustments.
- Podcast playback foundation using the existing media playback engine.
- Podcast episode queue items and saved playback progress.
- Additive database migrations for the new preferences and podcast progress data.

### Planned and in progress

- A fuller podcast discovery and library experience.
- Audiobook library, chapter playback, and listening progress.
- Video playback for supported media.
- Further appearance and layout customization.
- Additional integration testing and performance refinement.

Feature availability may change as development continues. The mockups intentionally show the longer-term product direction.

## Technology

Spotube Plus builds on the existing Spotube technology stack, including:

- **Flutter and Dart** for the application.
- **Riverpod** for application state management.
- **Drift** for local database storage.
- **media_kit** for media playback.

The project is based on the upstream [Spotube repository](https://github.com/KRTirtho/spotube). Upstream components and dependencies remain subject to their respective licenses.

## Development

The active development branch is:

```bash
git clone --branch spotube-plus-development https://github.com/nyarara-derrick/spotube-plus.git
cd spotube-plus
```

Spotube Plus is a Flutter project. Follow the upstream contribution and build documentation for the existing platform prerequisites and Flutter setup:

- [Upstream contribution guide](https://github.com/KRTirtho/spotube/blob/master/CONTRIBUTION.md)
- [Flutter installation](https://docs.flutter.dev/get-started/install)

Build and release instructions for Spotube Plus will be documented after the development and verification process is complete. No release or APK download is advertised here yet.

## Roadmap

| Area | Status |
|---|---|
| Midnight Green visual foundation | Implemented |
| Shared UI refinement and responsive polish | Implemented |
| Theme accent and interface density preferences | Implemented |
| Podcast playback foundation | Implemented; further integration checks pending |
| Podcast discovery and library experience | In progress |
| Audiobooks and chapter progress | Planned |
| Video playback | Planned |
| Extended customization | Planned |
| Comprehensive testing and release builds | Pending |

## Credits and license

Spotube Plus is an independent project built on the Spotube open-source codebase. We acknowledge the original Spotube maintainers and contributors, and the developers of the libraries and services used by the project.

The upstream project is licensed under the **BSD 4-Clause License**. See the repository's [`LICENSE`](LICENSE) file and the applicable licenses of third-party dependencies for details.

---

<div align="center">

**Spotube Plus**
*Play more. Do more.*

</div>
