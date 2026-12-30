import 'package:badgemagic/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

const List<Map<String, String>> presetGifs = [
  {'path': 'assets/gifs/bounce.gif'},
  {'path': 'assets/gifs/coffee.gif'},
  {'path': 'assets/gifs/cosmic_cat.gif'},
  {'path': 'assets/gifs/dino_run.gif'},
  {'path': 'assets/gifs/dvd.gif'},
  {'path': 'assets/gifs/ghost.gif'},
  {'path': 'assets/gifs/invader.gif'},
  {'path': 'assets/gifs/rain.gif'},
  {'path': 'assets/gifs/rocket.gif'},
  {'path': 'assets/gifs/skull.gif'},
  {'path': 'assets/gifs/smiley.gif'},
  {'path': 'assets/gifs/wave.gif'},
];

String localizedGifLabel(AppLocalizations l10n, String path) {
  switch (path) {
    case 'assets/gifs/bounce.gif':
      return l10n.gifBounce;
    case 'assets/gifs/coffee.gif':
      return l10n.gifCoffee;
    case 'assets/gifs/cosmic_cat.gif':
      return l10n.gifCosmicCat;
    case 'assets/gifs/dino_run.gif':
      return l10n.gifDinoRun;
    case 'assets/gifs/dvd.gif':
      return l10n.gifDvd;
    case 'assets/gifs/ghost.gif':
      return l10n.gifGhost;
    case 'assets/gifs/invader.gif':
      return l10n.gifInvader;
    case 'assets/gifs/rain.gif':
      return l10n.gifRain;
    case 'assets/gifs/rocket.gif':
      return l10n.gifRocket;
    case 'assets/gifs/skull.gif':
      return l10n.gifSkull;
    case 'assets/gifs/smiley.gif':
      return l10n.gifSmiley;
    case 'assets/gifs/wave.gif':
      return l10n.gifWave;
    default:
      return '';
  }
}

const Map<String, IconData> gifPreviewIcons = {
  'assets/gifs/bounce.gif': Icons.sports_basketball,
  'assets/gifs/coffee.gif': Icons.local_cafe,
  'assets/gifs/cosmic_cat.gif': Icons.pets,
  'assets/gifs/dino_run.gif': Icons.directions_run,
  'assets/gifs/dvd.gif': Icons.album,
  'assets/gifs/ghost.gif': Icons.face,
  'assets/gifs/invader.gif': Icons.videogame_asset,
  'assets/gifs/rain.gif': Icons.water_drop,
  'assets/gifs/rocket.gif': Icons.rocket_launch,
  'assets/gifs/skull.gif': Icons.dangerous,
  'assets/gifs/smiley.gif': Icons.sentiment_satisfied,
  'assets/gifs/wave.gif': Icons.waves,
};
