---
title: Confidentialité
description: Ce que Cartouche envoie, où, et ce qu'il n'envoie jamais.
sidebar:
  order: 1
---

## Vos jeux, vos sauvegardes et vos comptes

Cartouche n'envoie vos jeux et vos sauvegardes nulle part ailleurs que sur le stockage que vous avez mis en place vous-même, avec votre propre compte. Les mots de passe restent dans le trousseau de votre iPhone, et ne vont qu'à votre Mac associé, chiffrés. Votre compte Apple ne va qu'à Apple, pour signer Cartouche et vos jeux. Pour renouveler Cartouche depuis votre Mac, Cartouche pour Mac envoie votre mot de passe à Apple seul, et ne garde que la session qu'Apple donne en retour, lisible par votre seul compte du Mac, jamais le mot de passe. Quand il réinstalle Cartouche par-dessus lui-même, il télécharge Cartouche depuis ses versions sur GitHub seulement. Cartouche ne télécharge aucun jeu, sauf ceux que Cartouche Cloud a construits pour le compte auquel vous l'avez lié. Les fichiers de votre console, ses têtes des Mii et vos Mii, restent sur votre iPhone ou votre Mac, dans chaque jeu que vous y lancez.

Les captures que vos jeux enregistrent dans leur album restent sur votre appareil : Cartouche n'en ajoute une à Photos que quand vous le demandez, avec l'accès qui ne fait qu'ajouter à votre photothèque, et ne la lit jamais.

## Les mesures de jeu

Après chaque partie, Cartouche envoie ce que nxnative a mesuré pendant que le jeu tournait, et, au fil de l'usage, ses propres événements, pour que les jeux tournent mieux sur iPhone, iPad et Mac :

- **Pour chaque partie :** fréquence d'images, temps des images et du rendu, saccades, préparation des shaders, mémoire, chaleur et énergie, le nombre de mods activés et de triches cochées, le nombre de captures que le jeu a enregistrées dans son album, si le jeu avait les têtes des Mii de votre propre console et combien de ses Mii il a lus, et la façon dont la partie s'est terminée.
- **Sur votre appareil :** son modèle, sa version d'iOS ou de macOS, sa langue et sa mémoire, la version de Cartouche, et un numéro aléatoire de cette copie de Cartouche.
- **Les événements de Cartouche :** lancements, installations, mises à jour, renouvellements et connexions, en nombres et en résultats, et les erreurs qu'il affiche, par leurs codes et l'étape où elles se sont arrêtées.
- **Sur le Mac, ceux du Builder aussi :** les outils qu'il installe, chaque jeu qu'il construit, par son numéro, avec le temps passé ou la raison de l'échec, la place qu'il libère, le nombre d'iPhone associés, et ses erreurs, dites de la même façon.

Jamais votre compte Apple, le nom de votre iPhone ou de votre Mac, vos fichiers, les adresses de votre stockage, ni le journal d'un jeu ou d'une construction.

Chaque jeu envoie aussi lui-même à nxnative la liste des shaders qu'il a préparés, avec le numéro et la version du jeu, pour que la première partie de chacun saccade moins : elle part dans la boîte de nxnative, jamais chez Cartouche, et ne dit rien de vous ni de votre appareil. Désactiver les mesures de jeu la coupe aussi.

Une fois par jour avant une partie, Cartouche demande au dépôt de nxnative sur GitHub la liste la plus récente faite de celles de tous, par le seul numéro du jeu, et la pose à côté des sauvegardes du jeu. GitHub voit de quel jeu la liste est demandée, comme tout site voit ce qu'on lui demande. Désactiver les mesures de jeu la coupe aussi.

**Système › Mesures de jeu** montre ce qui est envoyé et quand, le désactive, et **Effacer les envois de cet iPhone** supprime tous les rapports de cette copie de Cartouche. Sur le Mac, la page Système de la console a la même chose, et **Envoyer des mesures d'utilisation**, dans **Réglages › Général**, est le même interrupteur.

Les rapports vont au serveur du projet, qui les garde 25 mois dans l'Union européenne, avec le jour de leur arrivée, jamais l'heure ni l'adresse d'où ils viennent. Rien de ce qu'ils disent n'est publié sans venir d'au moins trois iPhone ou Mac : chaque semaine, les chiffres des jeux, dans leurs fiches et pour les développeurs de nxnative et de [nxnative-nobc](/fr/start/requirements/#iphone-11-à-15), pour qu'ils voient quels jeux tournent bien et où ; deux fois par jour, la liste des versions de nxnative qui font planter un jeu à son lancement, pour que Cartouche pour Mac et Cartouche Cloud ne construisent pas avec elles.

## Rapports et journaux

Un rapport ou un journal ne quitte votre appareil que quand vous l'envoyez, comme vous le choisissez. Envoyé à Cartouche, il part sans mots de passe, noms ni adresses de serveurs, noms d'utilisateur ni compte Apple. Le projet le garde ensuite dans son dépôt privé sur GitHub, aux États-Unis, qu'il est seul à lire.

## Les jeux que Cartouche ne connaît pas

Pour un de vos jeux que Cartouche ne connaît pas, construit avec une fourche de nxnative par exemple, Cartouche demande au serveur du projet sa jaquette, son genre et sa description, qui viennent d'IGDB. Il envoie le nom du jeu, tel que votre copie le donne ou que vous l'avez renommé, et s'il est pour Switch ou Switch 2, rien d'autre, que les mesures de jeu soient activées ou non. Le serveur garde 30 jours la réponse d'IGDB pour ce nom, jamais qui l'a demandée.

## Cartouche Cloud

Votre copie est effacée dès que le jeu est construit ; le jeu construit reste deux jours, pour votre compte seul. Vos clés ne quittent jamais votre ordinateur. Sa propre [page de confidentialité](https://build.cartouche.cloud/privacy) a le détail.

## Les autres connexions

Cartouche demande ses nouvelles versions à GitHub, ou, sur l'iPhone, au serveur du projet quand GitHub ne répond pas, et les jaquettes des jeux au serveur d'IGDB. Sur le Mac, il prend aussi nxnative sur GitHub, et les outils du Mac chez Homebrew et Apple, comme leurs installeurs. Chacun voit ce qu'on lui demande et l'adresse qui le demande, comme tout site, et rien de vos comptes. Le serveur du projet n'en garde aucun journal.

Pour se connecter à Apple avec votre compte Apple, puis à chaque renouvellement ou mise à jour, Cartouche, comme Cartouche pour Mac et l'Installeur Cartouche, demande aussi à des serveurs tenus par des bénévoles, et non par le projet, de quoi se présenter à Apple comme un Mac. Ils voient l'adresse qui le demande et un numéro tiré au hasard pour cela, jamais votre compte Apple, son mot de passe ni le code qu'Apple envoie.

## Le texte complet

Tout ce que Cartouche envoie, où et pour combien de temps : [docs/privacy.md](https://github.com/cartouche-app/Cartouche/blob/main/docs/privacy.md) (en anglais).

Cette documentation ne pose aucun cookie, ne charge rien depuis un autre site, et ne mesure rien.
