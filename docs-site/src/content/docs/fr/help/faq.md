---
title: Questions
description: Les questions qu'on pose sur Cartouche, Cartouche pour Mac et Cartouche Cloud.
sidebar:
  order: 2
---

## Cartouche est-il gratuit ?

Oui. C'est un logiciel libre sous AGPL-3.0, et il fonctionne avec un compte Apple gratuit. Seul Cartouche Cloud, qui construit vos jeux si vous n'avez pas de Mac, est payant, par construction réussie.

## Faut-il un ordinateur ?

Pas avec SideStore : [ajoutez-y la source de Cartouche](/fr/start/sidestore/). Sinon une fois, pour installer Cartouche depuis un Mac ou un PC Windows. Il se renouvelle et se met ensuite à jour depuis l'iPhone ou l'iPad. Construire vos jeux demande un Mac à puce Apple, avec Cartouche pour Mac, ou un ordinateur et Cartouche Cloud.

## Quels jeux tournent ?

Ceux que nxnative fait tourner en natif. Dans Cartouche, **Tous les jeux** liste chaque jeu qui a un profil dans nxnative, et sa fiche dit s'il tourne sur votre iPhone ou votre iPad ; le filtre **Sur Mac** montre ceux que nxnative fait tourner sur le Mac.

## Cartouche est-il livré avec ces jeux ?

Non. Cartouche ne fournit aucun jeu, aucune clé et aucun firmware : vous construisez les vôtres à partir de vos propres copies. Il montre leurs jaquettes officielles, qui viennent d'IGDB. Voir [Aucun jeu fourni](/fr/about/legal/).

## Comment construire mes jeux ?

Avec [Cartouche pour Mac](/fr/mac/install/), sur un Mac à puce Apple : montrez-lui le dossier de vos copies et votre dossier des jeux, et il installe ce dont il a besoin, construit chaque jeu avec nxnative, puis le reconstruit quand nxnative l'améliore. Sans Mac, [Cartouche Cloud](/fr/cloud/) les construit pour vous.

## Puis-je ajouter les mises à jour et DLC d'un jeu ?

Oui. Avec Cartouche pour Mac, mettez-les avec le jeu dans votre dossier des dumps : le Builder les construit avec lui, et reconstruit le jeu quand vous en ajoutez un nouveau. Avec Cartouche Cloud, envoyez-les avec le jeu de base. Voir [Mises à jour et DLC](/fr/mac/builder/#mises-à-jour-et-dlc) sur le Mac, et [sur Cartouche Cloud](/fr/cloud/#mises-à-jour-et-dlc).

## Cartouche fonctionne-t-il sur iPad et sur Mac ?

Sur un iPad à puce M1 ou plus récente, c'est la même app que sur l'iPhone ([Sur iPad](/fr/iphone/ipad/)). Sur un Mac à puce Apple, Cartouche pour Mac construit aussi chacun de vos jeux pour le Mac et l'y fait jouer, avec les mêmes sauvegardes et les mêmes connexions que votre iPhone et votre iPad.

## Mes jeux comptent-ils parmi les trois apps d'un compte gratuit ?

Non. Vos jeux tournent dans Cartouche, la seule de vos apps dont ils ont besoin.

## Puis-je jouer sur ma TV ?

Oui : branchez l'iPhone à la TV par un câble, ou recopiez son écran par AirPlay. La TV montre le jeu seul, et les commandes restent sur l'iPhone. Il n'y a pas de version Apple TV.

## Puis-je jouer à plusieurs ?

Oui, dans un jeu qui a un mode multijoueur local : chaque joueur sur son iPhone, son iPad ou son Mac, sur le même Wi-Fi, avec **Jeu en réseau local** activé dans les réglages du jeu ([comment faire](/fr/iphone/playing/#à-plusieurs-sur-le-même-wi-fi)). Pas par Internet.

## Quelles manettes fonctionnent ?

Les manettes qu'iOS prend en charge, en Bluetooth ou par câble : chaque écran de Cartouche, et vos jeux, les acceptent. Le tactile fonctionne partout aussi.

## Puis-je utiliser mon propre certificat de signature ?

Oui, depuis un ordinateur, avec l'Installeur Cartouche : voir [Votre propre certificat](/fr/installer/own-certificate/). Une copie de Cartouche signée par une autre app sur l'iPhone ne lance aucun jeu, sauf celle de la source de Cartouche pour SideStore.

## Que garde Cartouche Cloud de mes jeux ?

Votre copie, le temps de la construire : elle est effacée dès que le jeu est construit, et au plus tard deux jours après l'envoi. Le jeu construit reste deux jours, pour votre compte seul. Vos clés ne lui parviennent jamais. Voir [Cartouche Cloud](/fr/cloud/#ce-quil-garde).

## Cartouche envoie-t-il des données ?

Des mesures de vos parties, comme la fréquence d'images et la mémoire, et, sur le Mac, de ses constructions, pour que les jeux tournent mieux ; jamais vos fichiers, vos sauvegardes ni vos comptes. Vous pouvez les désactiver dans **Système › Mesures de jeu**, sur l'iPhone comme sur le Mac. Voir [Confidentialité](/fr/about/privacy/).

## Comment supprimer Cartouche ?

**D'un iPhone ou d'un iPad**, supprimez-le comme toute autre app. Ses jeux partent avec lui, et leurs sauvegardes aussi, sauf celles de votre dossier des sauvegardes. Ouvrez d'abord [**Système › Réinitialiser Cartouche**](/fr/iphone/system/#réinitialiser-cartouche) : il nomme les sauvegardes qui n'y sont pas et peut les y envoyer. Il efface ensuite vos jeux et, avec eux, ce qu'iOS garde d'une app supprimée : votre identifiant Apple et les mots de passe de votre stockage. Pour réparer ou mettre à jour Cartouche, ne le supprimez pas : installez-le à nouveau par-dessus, avec le même compte Apple, et vos jeux et vos sauvegardes restent.

**D'un Mac**, désactivez **Construire ce qui est dû chaque nuit** dans les réglages, quittez Cartouche et mettez-le à la corbeille. Puis, dans le Finder, choisissez **Aller › Aller au dossier**, tapez `~/Library/Application Support/Cartouche Builder`, et mettez aussi ce dossier à la corbeille : il contient nxnative, les dossiers de construction de vos jeux, qui prennent le plus de place, et les mots de passe de votre stockage. Si vous n'avez jamais choisi de dossier des sauvegardes, son dossier `Saves` contient vos sauvegardes : mettez-le d'abord ailleurs. Vos dumps, votre dossier de jeux et les apps des jeux sur ce Mac restent.

## Quelles langues parle Cartouche ?

Anglais, français, espagnol et allemand : Cartouche suit la langue de votre iPhone, de votre iPad ou de votre Mac, comme l'Installeur. Cette documentation aussi.
