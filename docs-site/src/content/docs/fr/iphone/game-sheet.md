---
title: La fiche d'un jeu
description: Ce que dit la fiche d'un jeu, comment elle vérifie votre iPhone, et tout ce qu'elle permet de faire avec votre jeu.
sidebar:
  order: 2
---

Chaque jeu a sa fiche : **Fiche** sur l'accueil, ou <kbd>X</kbd> sur une manette. Elle dit si le jeu tourne sur votre iPhone ou votre iPad, et rassemble tout ce que vous pouvez faire avec lui.

![La fiche d'un jeu](../../../../assets/screens/fr-iphone-sheet-mine.webp)

## En haut

- **Jouer** et **Réglages du jeu** pour votre propre jeu ; **Reprendre**, **Réglages du jeu** et **Quitter** quand il est [en pause derrière la console](/fr/iphone/playing/).
- **Installer depuis** votre dossier de jeux, pour un jeu qui s'y trouve sans être installé, ou **Importer ma copie** pour un jeu que vous n'avez pas.
- **Mettre à jour depuis** votre dossier de jeux quand il contient une construction plus récente, avec la construction installée et la nouvelle.
- Sous **Jouer**, pour un jeu qui [demande plus de mémoire qu'il n'en a derrière la console](/fr/iphone/playing/#un-jeu-qui-demande-plus-de-mémoire), ou dont le [**Micro**](/fr/iphone/game-settings/#le-micro) est activé, une ligne dit qu'il démarre à la place de Cartouche, et que revenir à Cartouche le ferme.

## Ce qu'elle vous dit

- **La description**, la vôtre ou celle d'IGDB. L'iPhone la traduit dans la langue de Cartouche, avec **Voir l'original** à côté.
- **Temps de jeu et taille :** combien de temps vous avez joué, combien de fois et quand pour la dernière fois ; la place que prennent le jeu et ses données sur cet iPhone, et la taille de son IPA dans votre dossier de jeux.
- **Ce que le jeu demande** face à ce que cet iPhone a : la mémoire, la version d'iOS et la puce graphique. Quand tout y est, cela tient en une ligne, *Cet iPhone a tout ce qu'il faut*.
- **Les résultats des testeurs**, ceux de votre modèle d'abord : comment le jeu y tourne, d'après ce que d'autres joueurs ont mesuré. Leurs notes sont traduites aussi.
- **Détails techniques :** les réglages conseillés, ce que nxnative dit du jeu, et la construction installée.

Sur un iPhone dont la puce graphique ne lit pas les textures BC (iPhone 15 et plus anciens), un jeu se joue une fois construit pour lui, avec nxnative-nobc ([iPhone 11 à 15](/fr/start/requirements/#iphone-11-à-15)). La fiche d'un jeu dont vous n'avez pas de copie dit comment cette construction y tournerait, et qui la fait. Une copie construite ainsi dit *Textures converties pour ce GPU par la construction de ce jeu* ; toute autre s'arrête avant sa première image, et sa fiche le dit.

## Ce que vous pouvez faire

- **[Réglages du jeu](/fr/iphone/game-settings/) :** fréquence d'images, échelle de rendu, portable ou TV, langue du jeu, et plus encore.
- **[Sauvegardes](/fr/iphone/saves/) :** où elles sont gardées, remettre une copie plus ancienne, ou faire venir une sauvegarde de votre console.
- **[Mods](#mods) :** des fichiers qui changent les textures, les textes, la musique ou les niveaux du jeu, activés dans l'ordre que vous choisissez.
- **[Triches](#triches) :** le fichier de triches d'Atmosphère du jeu, avec les triches que vous voulez cochées.
- **[Amiibo](#amiibo) :** l'un de vos amiibo, depuis les fichiers `.bin` de vos propres figurines, sur le lecteur du jeu à son démarrage, ou pendant la partie.
- **[Album](#album) :** les captures que le jeu a enregistrées depuis son mode photo, à garder dans Photos ou à partager.
- **Modifier les infos du jeu :** donnez à votre jeu un nom, une plateforme, un genre, une description et une jaquette à vous, depuis Photos ou Fichiers. Ils restent sur cet iPhone. **Revenir aux infos de Cartouche** les annule. Un jeu hors de la liste de nxnative, construit avec une fourche par exemple, trouve sa jaquette et son genre sur IGDB par son nom.
- **Siri et écran d'accueil :** ce qu'il faut dire à Siri, *« Lance Stardew Valley dans Cartouche »*, comment donner au jeu sa propre icône sur l'écran d'accueil avec l'action Raccourcis **Lancer un jeu**, et comment le lancer quand votre manette se connecte.
- **Partager le journal :** le journal du jeu, pour qui vous aide, par Messages, Mail ou AirDrop, ou **Envoyer à Cartouche**, qui retire d'abord vos chemins, adresses et noms. Pour l'envoyer à Cartouche, touchez ce qui ne va pas : **Plantage**, **Blocage ou chargement infini**, **Image**, **Son**, **Lenteur** ou **Tout va bien**. Si rien de cela ne convient, écrivez-le. Vous voyez ce qui part avant que ça parte.
- **Constructions sur** votre Mac : avec un Mac associé, où en est la construction du jeu là-bas, et un bouton pour la lancer ou l'arrêter. Voir [Votre iPhone et votre Mac](/fr/mac/iphone/).
- **Copier vers** votre dossier de jeux, et **Désinstaller**, qui demande si ses sauvegardes restent.

<div class="screens">

![Modifier les infos du jeu](../../../../assets/screens/fr-iphone-game-info.webp)

![Siri et écran d'accueil](../../../../assets/screens/fr-iphone-game-shortcuts.webp)

![Le journal d'un jeu, prêt à partager](../../../../assets/screens/fr-iphone-gamelog.webp)

</div>

## Mods

Un mod change les textures, les textes, la musique ou les niveaux d'un jeu : le jeu lit ses fichiers à la place des siens. **Mods**, sur la fiche, dit combien sont activés. **Ajouter un mod** en prend un dans Fichiers, en dossier ou en ZIP, comme les mods circulent : Cartouche garde son dossier `romfs`, où qu'il soit dedans. Un choix qui contient plusieurs mods les donne tous, désactivés.

- Activez ou désactivez chaque mod. Quand deux changent le même fichier, celui du haut l'emporte : **Monter** et **Descendre** règlent l'ordre. Jusqu'à 16 peuvent être activés à la fois.
- Les changements valent au prochain lancement du jeu. Quittez d'abord le jeu s'il est en pause derrière la console.
- Un mod ajouté avec une autre version du jeu le dit : un mod fait pour une version peut ne pas marcher avec une autre.
- Un mod qui change aussi le code du jeu, avec un dossier `exefs`, ne peut pas marcher sur un iPhone ou un iPad : iOS n'exécute que le code signé avec le jeu. Cartouche le dit et le laisse de côté. Cartouche sur le Mac le prend ([La console sur le Mac](/fr/mac/console/)) ; celui qui vient de votre Mac par votre dossier de sauvegardes reste désactivé ici.
- Avec un dossier de sauvegardes, choisi dans **Système › Stockage**, vos mods vous suivent sur vos autres iPhone, iPad et Mac, dans le même ordre, chacun activé ou non comme ici : ils partent avec les sauvegardes du jeu, et arrivent quand vous installez le jeu et avant de jouer. Un mod supprimé ici disparaît aussi de vos autres appareils. Sans dossier, ils restent sur cet iPhone. **Supprimer** retire un mod et ses fichiers.

Cartouche ne télécharge aucun mod : vous apportez les vôtres.

## Triches

Une triche change des valeurs dans la mémoire du jeu pendant qu'il tourne : vies, argent, objets. Cartouche lit les fichiers de triches d'Atmosphère, les fichiers texte qu'on partage pour une Switch, chacun nommé d'après la build du jeu pour laquelle il est fait, comme `0123456789ABCDEF.txt`. **Triches**, sur la fiche, dit combien sont cochées. **Ajouter des triches** prend le fichier du jeu dans Fichiers, en `.txt`, ou un dossier ou un ZIP qui le contient, à sa racine ou sous `atmosphere/contents/<title ID>/cheats/`, comme sur la carte microSD d'une Switch.

- Cochez les triches que vous voulez. Le code maître d'un fichier est toujours actif : les autres triches peuvent en avoir besoin. Un fichier avec des sections montre les triches de chacune sous son nom.
- Un fichier que `scripts/cheat_anchor.py` de nxnative a fait pour la version installée en dit plus, dans le `<build>.meta.tsv` qu'il écrit à côté, qu'**Ajouter des triches** apporte avec le `.txt` : la note d'une triche, sous son nom ; une paire marche et arrêt, en une seule triche à cocher ; une valeur que vous tapez sous sa triche, dans ses bornes, dès le prochain lancement du jeu, ou celle du fichier si vous la laissez vide ; et une triche qui s'applique une fois, pendant que le jeu tourne, depuis la fenêtre Cheats de nxnative sur un Mac, qu'un iPhone ne peut pas appliquer. Les triches qu'il a laissées de côté pour cette version sont listées sous **Absentes de cette version**.
- Les triches cochées s'appliquent au prochain lancement du jeu. Quittez d'abord le jeu s'il est en pause derrière la console. Une triche peut dérégler un jeu : si c'est le cas, décochez-la, ou **Tout décocher**.
- Un fichier de triches est fait pour une version du jeu : la fiche liste les triches de la version installée et garde à part les fichiers des autres versions, qui ne marchent qu'avec la leur. Un `.txt` dont le nom ne dit pas sa version est pris pour la version installée. Quand la version installée n'en a pas, Cartouche sur votre Mac le fait à partir du fichier d'une autre version, avec `cheat_anchor.py` de nxnative, qui ne peut pas tourner sur un iPhone, et il arrive ici par votre dossier des sauvegardes ([La console sur le Mac](/fr/mac/console/#triches)).
- Sur un iPhone ou un iPad, seules les triches qui changent les données du jeu marchent : une triche qui change son code reste désactivée, car iOS n'exécute que le code signé avec le jeu. Une triche avec une instruction que nxnative n'exécute pas, ou une ligne qui n'est pas du code, reste désactivée aussi, et dit pourquoi.
- Avec un dossier de sauvegardes, vos triches vous suivent sur vos autres appareils, cochées comme ici. Une triche qui change le code du jeu, cochée sur votre Mac, reste désactivée sur cet iPhone, et cochée pour votre Mac. Sans dossier de sauvegardes, elles restent sur cet iPhone. **Supprimer ces triches** retire le fichier, ici et sur vos autres appareils.

Cartouche ne télécharge aucune triche : vous apportez les vôtres.

## Amiibo

Un amiibo est une figurine qu'un jeu lit pour débloquer quelque chose : une tenue, un objet, un personnage. Cartouche lit les fichiers `.bin` tirés de vos propres figurines, la copie de la puce de la figurine, de 520 à 572 octets. **Amiibo**, sur la fiche, dit celui avec lequel le jeu démarre. **Ajouter des amiibo** prend un ou plusieurs fichiers dans Fichiers, ou un dossier qui en contient : vous les ajoutez une fois, et chaque jeu peut en choisir un.

- Choisissez l'amiibo avec lequel le jeu démarre, ou **Aucun amiibo**. Le jeu le trouve la première fois qu'il en cherche un après son démarrage, une fois par partie, comme une figurine posée sur la manette puis retirée.
- Le choix s'applique au prochain lancement du jeu. Pendant que le jeu est en pause derrière la console, **Poser** met un amiibo sur son lecteur tout de suite, pour le moment où le jeu en demande un ; posez-le à nouveau chaque fois que le jeu le demande. **Le retirer du lecteur** le vide. Un jeu lancé avant que vous ajoutiez votre premier amiibo doit être relancé pour cela.
- Ce que la figurine garde d'elle-même ne passe pas : son surnom, son Mii et ses progrès. Le jeu la voit neuve, et garde ce qu'il enregistre pour elle sur cet iPhone.
- Un fichier qui n'est pas celui d'un amiibo, ou pas de sa taille, reste dehors, et Cartouche dit pourquoi.
- Un jeu construit avant le 30 novembre 2026 ne lit pas les amiibo : construisez-le à nouveau.
- Avec un dossier de sauvegardes, choisi dans **Système › Stockage**, vos amiibo vous suivent sur vos autres iPhone, iPad et Mac, et celui avec lequel chaque jeu démarre aussi : ils arrivent quand vous installez un jeu et avant de jouer. Un amiibo retiré ici disparaît aussi de vos autres appareils, et deux amiibo du même nom ajoutés sur deux appareils restent tous les deux, l'un avec un numéro après son nom. Sans dossier de sauvegardes, ils restent sur cet iPhone. **Retirer** en supprime un, pour tous vos jeux.

Cartouche ne fournit aucun fichier d'amiibo : vous apportez les vôtres.

## Album

Un jeu qui a un mode photo, ou un appareil photo à lui, enregistre ses captures dans son album, comme sur une console. Dès sa première capture, la fiche montre les plus récentes à la suite ; **Album** les ouvre toutes, les plus récentes d'abord, et une capture en grand, la suivante d'un glissement.

- **Enregistrer dans Photos** garde une capture dans votre photothèque, datée du moment où le jeu l'a enregistrée ; **Tout enregistrer dans Photos** les garde toutes. La première fois, iOS demande si Cartouche peut ajouter à Photos : il ne fait qu'ajouter des captures, et ne lit jamais votre photothèque.
- **Partager** envoie une capture par Messages, Mail ou AirDrop, ou à une autre app ; **Tout partager** les envoie toutes.
- **Supprimer** efface une capture de cet iPhone, après vous l'avoir demandé. Une copie enregistrée dans Photos y reste.
- Les captures sont gardées avec les sauvegardes du jeu sur cet iPhone, et effacées avec elles : enregistrez-les dans Photos pour les garder.

Un jeu construit avec un nxnative d'avant le 23 novembre 2026 n'enregistre aucune capture : **Enregistrer** dans son mode photo échoue. Construisez-le à nouveau avec un nxnative plus récent pour les enregistrer.

## Les jeux hors de la liste de nxnative

Un jeu pour lequel Cartouche n'a pas de fiche s'affiche quand même, avec *Pas encore de fiche*, et démarre : Cartouche ne peut simplement pas vérifier ce qu'il demande. Sa jaquette vient d'IGDB, par son ID du titre ou son nom.
