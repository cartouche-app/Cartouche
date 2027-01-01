---
title: La console sur le Mac
description: La console de Cartouche sur le Mac, y jouer à vos jeux avec vos sauvegardes les plus récentes, et le même stockage que votre iPhone.
sidebar:
  order: 3
---

**Console**, en haut de la fenêtre ou <kbd>⌘</kbd><kbd>1</kbd>, affiche la console de Cartouche, comme sur l'iPhone : vos jeux construits pour ce Mac, avec leurs jaquettes, le jeu en focus avec **Jouer**, et sa fiche à côté.

![La console de Cartouche sur le Mac](../../../../assets/screens/fr-mac-console.webp)

## Jouer sur le Mac

**Jouer** lance le jeu aussitôt, en plein écran, la fenêtre de Cartouche derrière lui, avec vos sauvegardes les plus récentes. <kbd>⌃</kbd><kbd>⌘</kbd><kbd>F</kbd> le met dans une fenêtre. Quand le jeu s'arrête, Cartouche revient au premier plan.

- **Réglages du jeu** ouvre les réglages du jeu sur sa fiche, comme sur l'iPhone, avec ceux du Mac : mode d'affichage, **Plein écran** ou **Fenêtre**, et manettes.
- **Mouvement**, dans ces réglages, dit ce que le jeu suit quand vous [visez ou inclinez par le mouvement](/fr/iphone/game-settings/#le-mouvement) : **Automatique**, votre manette si elle a un gyroscope, **Le stick droit**, pour une manette qui n'en a pas, ou **Désactivé**. Pendant la partie, <kbd>⇧</kbd><kbd>⌘</kbd><kbd>G</kbd>, dans la fenêtre du jeu, fait passer le stick droit de la caméra au mouvement, et inversement.
- Le jeu parle la langue de votre Mac quand il l'a, jusqu'à ce que vous en choisissiez une.
- Un jeu que garde votre NAS et qui n'est pas encore sur ce Mac apparaît aussi : **Installer depuis le NAS** l'installe, puis **Jouer** le lance. **Arrêter**, sur sa carte, met fin à une installation : ce qui est déjà copié est effacé, et la version que vous aviez déjà sur ce Mac reste jouable. Le menu à côté de **Ma bibliothèque** les montre tous, seulement les **Installés** sur ce Mac, ou seulement ceux **À installer**, comme sur l'iPhone.
- **Retirer de ce Mac** met son app à la corbeille ; le jeu reste dans votre dossier des jeux.
- Quand la dernière manette se déconnecte en pleine partie, le jeu se met en pause 3 secondes plus tard et Cartouche revient au premier plan, en le disant. Une manette reconnectée relance le jeu, comme **Reprendre**, ou le jeu ramené au premier plan depuis le Dock. **Système › Pendant une partie** le désactive.

La fiche dit aussi combien de temps vous avez joué au jeu sur ce Mac et s'il y tourne.

## Vos sauvegardes sur le Mac

Le Mac garde les sauvegardes des jeux qui y sont joués à jour avec votre dossier des sauvegardes, comme l'iPhone : la copie la plus récente arrive avant qu'un jeu démarre, et les sauvegardes du Mac partent quelques secondes après que le jeu a sauvegardé. Quand les deux côtés ont changé, les sauvegardes écrites en dernier gagnent et les autres sont gardées en copie. Tous les profils du jeu suivent, avec la place que le jeu a faite à chacun, et les shaders qu'il a préparés reviennent, comme sur l'iPhone. La fiche les montre, avec **Synchroniser avec … maintenant** et **Remettre une copie**, et fait venir une sauvegarde de votre console comme sur l'iPhone. **Remettre une copie** propose aussi, sous **Sur ce Mac**, les copies que chaque jeu fait de ses sauvegardes à son lancement, pour revenir au début d'une partie ([Vos sauvegardes](/fr/iphone/saves/)).

Quand votre dossier des sauvegardes n'est plus là depuis trois jours, un NAS éteint par exemple, l'accueil de la console le dit, et ouvre la page Stockage, qui dit pourquoi. Les sauvegardes partent dès qu'il est de nouveau là.

La copie, sur ce Mac, d'un jeu que garde votre NAS reste hors de Time Machine : elle revient depuis le NAS. Les sauvegardes du jeu, elles, y vont.

Sans dossier des sauvegardes de votre choix, Cartouche pour Mac garde les sauvegardes dans son propre dossier, sur ce Mac seulement : une fois votre première partie finie, l'accueil de la console vous propose d'en choisir un, sur iCloud Drive ou votre NAS, et son × retire la proposition pour de bon.

## Mods

La fiche d'un jeu a aussi **Mods** sur le Mac, comme sur l'iPhone ([La fiche d'un jeu](/fr/iphone/game-sheet/#mods)) : ajoutez un mod depuis un dossier ou un ZIP de ce Mac, activez-le ou désactivez-le et réglez l'ordre. Un mod qui change aussi le code du jeu, avec un dossier `exefs` de modules, marche sur le Mac : Cartouche prépare son code pour la version du jeu de ce Mac quand vous l'ajoutez, avec nxnative, et à nouveau avant que le jeu démarre s'il a été reconstruit. Sous le mod, la fiche dit si son code est préparé ; si nxnative n'a pas pu le préparer, le mod reste hors du jeu, et la fiche dit pourquoi, avec **Préparer à nouveau** et **Copier le rapport**. Il faut que le Builder ait installé nxnative. Un mod qui remplace le code du jeu lui-même, son `main`, ne marche pas. Avec un dossier de sauvegardes sur une de vos connexions, ils vous suivent sur vos iPhone et iPad, dans le même ordre et chacun activé ou non comme ici, et les leurs arrivent ici.

## Triches

La fiche d'un jeu a aussi **Triches** sur le Mac, comme sur l'iPhone ([La fiche d'un jeu](/fr/iphone/game-sheet/#triches)) : ajoutez le fichier de triches du jeu depuis ce Mac, en `.txt`, en dossier ou en ZIP, et cochez les triches que vous voulez. Sur le Mac, une triche qui change le code du jeu marche aussi. Avec un dossier de sauvegardes sur une de vos connexions, elles vous suivent sur vos iPhone et iPad, cochées comme ici : une triche qui change le code du jeu y reste désactivée, et cochée ici. Une triche qui s'applique une fois, d'un fichier que `cheat_anchor.py` de nxnative a fait, s'applique pendant que le jeu tourne : dans la barre des menus du jeu, choisissez **Cheats › Show Cheats Window** (⇧⌘C), puis **Apply**.

Un fichier de triches est fait pour une version du jeu : reconstruit depuis une autre version, le jeu garde ses triches sous **Autres versions du jeu**, que nxnative n'exécute pas. Sur la page d'une version qui n'en a pas, **Les faire à partir du fichier de la version …** fait faire ce fichier pour la version installée par `cheat_anchor.py` de nxnative, avec le code du jeu des deux versions, que Cartouche trouve parmi les fichiers du jeu dans votre dossier des dumps : son dump, son ZIP, ou son NSP ou son XCI avec votre `prod.keys`. Cela peut prendre quelques minutes. Vos coches et les valeurs que vous avez tapées suivent, et une triche dont la place n'est pas trouvée dans cette version est listée sous **Absentes de cette version**. Avec un dossier des sauvegardes, le nouveau fichier vous suit sur vos iPhone et iPad, qui ne peuvent pas le faire.

## Amiibo

La fiche d'un jeu a aussi **Amiibo** sur le Mac, comme sur l'iPhone ([La fiche d'un jeu](/fr/iphone/game-sheet/#amiibo)) : ajoutez les fichiers `.bin` de vos propres figurines depuis ce Mac, et choisissez celui que le jeu trouve sur son lecteur à son démarrage, ou, pendant la partie, posez-en un sur son lecteur depuis la console, comme le fait le menu Amiibo de la fenêtre du jeu. Avec un dossier de sauvegardes, vos amiibo et celui avec lequel chaque jeu démarre vous suivent entre ce Mac et vos iPhone et iPad ; sans dossier, ils restent sur ce Mac.

## Album

La fiche d'un jeu montre aussi son **Album** sur le Mac, comme sur l'iPhone ([La fiche d'un jeu](/fr/iphone/game-sheet/#album)) : les captures que le jeu a enregistrées depuis son mode photo, que nxnative garde dans le dossier Images de ce Mac, sous `nxnative`, dans un dossier pour chaque jeu. **Enregistrer dans Photos**, **Partager** et **Afficher dans le Finder** pour chaque capture ou pour toutes ; **Supprimer** met une capture dans la corbeille.

## Système

**Système**, dans le dock de la console, ouvre la page Système de l'iPhone avec les sections propres à ce Mac :

- **Votre premier jeu :** le guide, en trois étapes pour ce Mac : l'assistant de configuration, un jeu construit pour ce Mac, et ce jeu joué.
- **Stockage :** vos connexions, les mêmes que celles de vos iPhone associés, et les dossiers des jeux et des sauvegardes du Mac ([plus bas](#le-même-stockage-que-votre-iphone)).
- **Ouvrir le Builder**, avec ses réglages.
- **Pendant une partie :** **Mettre en pause si la manette se déconnecte** ([plus haut](#jouer-sur-le-mac)).
- **Fichiers de votre console :** les têtes des Mii et vos Mii, ajoutés une fois depuis votre console comme sur l'iPhone ([La page Système](/fr/iphone/system/#les-fichiers-de-votre-console)), dans le dossier propre à nxnative sur ce Mac, que lit chaque jeu.
- **Ce Mac :** son modèle, sa puce et macOS, et si sa puce graphique a ce dont nxnative a besoin.
- **Mises à jour :** celles de Cartouche pour Mac, avec **Rechercher une mise à jour** et **Installer les mises à jour tout seul**.
- **Mesures de jeu**, **Licences** et **Signaler un problème**, comme sur l'iPhone.

## Le même stockage que votre iPhone

Vos iPhone associés et le Mac gardent les mêmes connexions à votre stockage, mots de passe compris : un dossier partagé, un bucket S3, un serveur FTP ou SFTP ou votre Google Drive ajouté sur l'un arrive sur l'autre. Le dossier des jeux et le dossier des sauvegardes choisis sur l'un sont gardés par les deux.

![La page Stockage de la console sur le Mac](../../../../assets/screens/fr-mac-console-storage.webp)

Quand le dossier des jeux choisi sur l'iPhone est sur l'une de vos connexions, le Builder y envoie chaque jeu qu'il construit, un à la fois, pour que votre iPhone les trouve même quand le Mac dort.
