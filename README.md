<p align="center"><img src="docs/presentation-vague.jpg" width="100%" alt="Un surfeur sur une vague, entouré en rouge avec Screen Pen : « Tu entoures. Ça continue. »"></p>

<p align="center"><img src="docs/icon.png" width="96" alt="Icône de Screen Pen"></p>

<h1 align="center">Screen Pen</h1>

<p align="center"><b>Draw on your Mac screen, without stopping what runs under it.</b><br>
<a href="README.en.md">Read in English</a></p>

Une appli Mac native, gratuite et open source : un petit bandeau flottant pour dessiner par-dessus n'importe quel écran, capturer une zone et filmer l'écran. L'appli en dessous garde la main, donc une vidéo, une visio ou une démo continue pendant que vous annotez.

Construite entièrement avec Claude Code, par un entrepreneur qui ne code pas. Utilisée tous les jours pour mes démos et mes formations.

<p align="center"><a href="https://github.com/RomainLegeais444/screen-pen/releases/latest/download/Screen-Pen.dmg"><b>⬇ Télécharger Screen Pen pour Mac</b></a><br>
Gratuit, macOS 15 ou plus récent, puce Apple ou Intel. <a href="#installer">Comment l'installer</a></p>

<p align="center"><img src="docs/demo.gif" width="100%" alt="Démonstration : stylo, flèche, surligneur, cadre, trait temporaire, texte, annulation et capture"></p>

<p align="center"><a href="docs/demo.mp4">Voir la démo en haute définition (40 secondes)</a></p>

## Ce qu'elle fait

<p align="center"><img src="docs/presentation-ici.png" width="100%" alt="« Regarde ici. » entouré et fléché en rouge, avec le bandeau de Screen Pen"></p>

1. **Dessiner par-dessus tout** : stylo, surligneur, ligne, flèche, cadre, cercle et texte. Maj donne une ligne bien droite, un carré, un rond parfait.
2. **Montrer sans laisser de trace** : le trait temporaire s'efface tout seul, au bout de deux secondes par défaut (durée réglable, voir 12), comme un pointeur laser.
3. **Ne rien interrompre** : le calque de dessin ne prend jamais le focus, la vidéo ou la démo en dessous continue.
4. **Annuler plutôt que gommer** : ⌘Z retire le dernier tracé, la corbeille efface tout.
5. **Capturer** : glissez sur une zone, ou un clic pour tout l'écran. Une vignette s'affiche dans le coin, l'image est enregistrée et copiée dans le presse-papiers.
6. **Filmer l'écran avec le son** : le son du Mac est toujours enregistré, votre voix aussi si le micro est allumé. Vous dessinez pendant que ça filme, le minuteur rouge du bandeau arrête d'un clic, la vidéo part dans `~/Movies/Screen Pen`.
7. **Grossir un détail** : la loupe suit la souris, posée à côté pour que la flèche ne cache rien, et agrandit ce qui est dessous, dessins compris (×1,5 à ×4, ⌃⌥ + molette). Elle apparaît dans les vidéos, pas dans les captures.
8. **Bandeau réduit** : repliez-le sur vos outils favoris, choisis dans le menu de l'icône crayon.
9. **Montrer le curseur** : un anneau coloré entoure la souris, pour la retrouver d'un coup d'œil (⌃⌥H).
10. **Spotlight** : l'écran s'assombrit, sauf un cercle autour de la souris (⌃⌥P).
11. **Tableau blanc** : un fond blanc pour dessiner ou expliquer sur une page vide (⌃⌥B). Il s'éteint en repassant à la souris, pour que les clics passent aux applis dessous.
12. **Durée de l'encre** : le trait laser s'efface en 1, 2, 4 ou 8 secondes, réglable dans le menu de l'icône crayon.

Le bandeau n'apparaît jamais dans vos captures ni dans vos vidéos.

<p>
<img src="docs/exemple-annotations.png" alt="Un tableau de bord annoté : chiffre entouré, ligne surlignée, flèche, texte et cadre" width="49%">
<img src="docs/exemple-loupe.png" alt="La loupe ronde grossit le chiffre entouré" width="49%">
<img src="docs/exemple-enregistrement.png" alt="Enregistrement en cours : minuteur rouge dans le bandeau pendant qu'on entoure un chiffre" width="49%">
<img src="docs/exemple-capture.png" alt="La vignette de la capture dans le coin de l'écran" width="49%">
<img src="docs/exemple-spotlight.png" alt="L'écran s'assombrit sauf autour de la souris, entourée d'un anneau rouge" width="49%">
<img src="docs/exemple-tableau.png" alt="Un schéma dessiné sur le tableau blanc" width="49%">
</p>

<p align="center"><img src="docs/toolbar.png" width="100%" alt="Le bandeau complet de Screen Pen"></p>

Appli de 2 Mo, 9 fichiers Swift, aucune dépendance. 35 tests automatiques.

## Raccourcis

| Raccourci | Action |
|---|---|
| **⌃⌥D** | Dessiner, ou revenir à la souris |
| **⌃⌥S** | Capturer |
| **⌃⌥R** | Lancer ou arrêter l'enregistrement |
| **⌃⌥C** | Tout effacer |
| **⌃⌥L** | Allumer ou éteindre la loupe |
| **⌃⌥H** | Allumer ou éteindre l'anneau autour du curseur |
| **⌃⌥P** | Allumer ou éteindre le spotlight (écran assombri sauf autour de la souris) |
| **⌃⌥B** | Allumer ou éteindre le tableau blanc (Échap pour sortir) |
| **⌃⌥ + molette** | Changer le zoom de la loupe |
| **⌘Z** | Éteindre la loupe, sinon annuler le dernier tracé |
| **Échap** | Revenir à la souris, éteindre la loupe, l'anneau, le spotlight et le tableau blanc |

⌘Z n'est pris qu'en mode dessin ou loupe allumée, Échap aussi quand l'anneau, le spotlight ou le tableau blanc est allumé : le reste du temps, ils restent à vos autres applis. Les raccourcis marchent en AZERTY comme en QWERTY.

## Installer

<p align="center"><img src="docs/presentation-peinture.jpg" width="100%" alt="Un trait de peinture blanche sort de l'écran d'un ordinateur : « Dessine sur ton écran. »"></p>

Sans Terminal, en cinq étapes.

1. **Téléchargez** [Screen-Pen.dmg](https://github.com/RomainLegeais444/screen-pen/releases/latest/download/Screen-Pen.dmg), puis ouvrez-le.
2. **Glissez** Screen Pen sur le dossier Applications, à côté.
3. **Ouvrez** Screen Pen depuis Applications. macOS affiche un avertissement et refuse : c'est normal, cliquez sur « Terminé » (surtout pas « Placer dans la corbeille »).
4. **Autorisez-la une fois** : menu Apple, Réglages Système, « Confidentialité et sécurité ». Descendez jusqu'à « Sécurité », cliquez sur « Ouvrir quand même », puis tapez le mot de passe de votre Mac. Le bouton reste affiché environ une heure après l'étape 3.
5. Le bandeau apparaît : c'est prêt.

Pourquoi cet avertissement ? L'appli est gratuite et n'est pas passée par la vérification payante d'Apple. Son code est public, vous pouvez le lire ici ou la compiler vous-même (plus bas). [L'aide d'Apple sur cette étape](https://support.apple.com/fr-fr/guide/mac-help/mh40616/mac).

**Mettre à jour** : quittez Screen Pen depuis l'icône crayon, puis refaites les étapes 1 à 4 en remplaçant l'ancienne. **Désinstaller** : quittez-la et mettez-la à la corbeille.

Au premier usage, macOS demande l'autorisation **Enregistrement de l'écran**, et **Micro** si vous l'allumez. Pas d'icône dans le Dock : tout se règle depuis l'icône crayon de la barre des menus (afficher ou masquer le bandeau, favoris, dossiers, lancement à l'ouverture, quitter).

### Compiler soi-même (développeurs)

Prérequis : macOS 15 ou plus récent, et Xcode 26 ou plus récent (pour Swift 6 et le compilateur d'icône).

```bash
git clone https://github.com/RomainLegeais444/screen-pen.git
cd screen-pen
./build.sh
open "/Applications/Screen Pen.app"
```

`./build.sh` compile l'appli, la signe et l'installe dans Applications. `./build.sh --no-install` la construit seulement dans `build/`. `./build.sh --dmg` prépare le fichier à télécharger.

## Bon à savoir

1. **Rien ne sort de votre Mac** : l'appli n'a aucun code réseau. Captures dans `~/Pictures/Screen Pen`, vidéos dans `~/Movies/Screen Pen`, rien d'autre n'est stocké.
2. **Écrans sensibles** : la copie des captures dans le presse-papiers se coupe depuis le menu de l'icône crayon.
3. **Aucune permission clavier** : les raccourcis sont enregistrés un par un, sans accès Accessibilité ni Surveillance de l'entrée. Rien n'enregistre vos frappes.
4. **Garder les autorisations d'une version à l'autre** : sans certificat, l'appli est signée « ad hoc » et macOS redemande l'enregistrement de l'écran à chaque compilation. Créez une fois, dans Trousseaux d'accès, un certificat auto-signé de type « Signature de code » nommé `Screen Pen Local Signing` : `build.sh` l'utilise tout seul.
5. **Comment elle a été construite** : Swift et AppKit purs, ScreenCaptureKit pour l'image et la vidéo, pas de projet Xcode. C'est la méthode que j'enseigne : [claude-code-entrepreneur-fr](https://github.com/RomainLegeais444/claude-code-entrepreneur-fr).

## Licence

MIT. Par Romain Legeais, Liberum Studio.
