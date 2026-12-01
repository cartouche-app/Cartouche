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

Après chaque partie, Cartouche envoie ce que nxnative a mesuré pendant que le jeu tournait, pour que les jeux tournent mieux sur iPhone, iPad et Mac :

- **Pour chaque partie :** fréquence d'images, temps des images et du rendu, saccades, préparation des shaders, mémoire, chaleur et énergie, le nombre de mods activés et de triches cochées, le nombre de captures que le jeu a enregistrées dans son album, si le jeu avait les têtes des Mii de votre propre console et combien de ses Mii il a lus, et la façon dont la partie s'est terminée.
- **Sur votre appareil :** son modèle, sa version d'iOS, sa langue et sa limite de mémoire, la version de Cartouche, et un numéro aléatoire de cette copie de Cartouche.
- **Les événements de Cartouche :** lancements, installations, mises à jour, renouvellements et connexions, en nombres et en résultats.

Jamais votre compte Apple, le nom de votre iPhone, vos fichiers, les adresses de votre stockage ni le journal d'un jeu.

Chaque jeu envoie aussi lui-même à nxnative la liste des shaders qu'il a préparés, avec le numéro et la version du jeu, pour que la première partie de chacun saccade moins : elle part dans la boîte de nxnative, jamais chez Cartouche, et ne dit rien de vous ni de votre appareil. Désactiver les mesures de jeu la coupe aussi.

Une fois par jour avant une partie, Cartouche demande au dépôt de nxnative sur GitHub la liste la plus récente faite de celles de tous, par le seul numéro du jeu, et la pose à côté des sauvegardes du jeu. GitHub voit de quel jeu la liste est demandée, comme tout site voit ce qu'on lui demande. Désactiver les mesures de jeu la coupe aussi.

**Système › Mesures de jeu** montre ce qui est envoyé et quand, le désactive, et **Effacer les envois de cet iPhone** supprime tous les rapports de cette copie de Cartouche. Sur le Mac, la page Système de la console a la même chose.

Les rapports sont supprimés après 25 mois. Ils ne sont publiés qu'en chiffres d'au moins trois iPhone, ou trois Mac, chaque semaine : dans les fiches des jeux, et pour les développeurs de nxnative, pour qu'ils voient quels jeux tournent bien et où.

## Rapports et journaux

Un rapport ou un journal ne quitte votre appareil que quand vous l'envoyez, comme vous le choisissez. Envoyé à Cartouche, il part sans mots de passe, noms ni adresses de serveurs, noms d'utilisateur ni compte Apple.

## Cartouche Cloud

Votre copie est effacée dès que le jeu est construit ; le jeu construit reste deux jours, pour votre compte seul. Vos clés ne quittent jamais votre ordinateur. Sa propre [page de confidentialité](https://build.cartouche.cloud/privacy) a le détail.

## Le texte complet

Tout ce que Cartouche envoie, où et pour combien de temps : [docs/privacy.md](https://github.com/cartouche-app/Cartouche/blob/main/docs/privacy.md) (en anglais).

Cette documentation ne pose aucun cookie, ne charge rien depuis un autre site, et ne mesure rien.
