---
title: La page Système
description: La signature de Cartouche et son renouvellement, la vérification de votre installation, l'automatisation de la nuit, les mises à jour, la mémoire, les fichiers de votre console, les mesures de jeu, signaler un problème, les autres apps et réinitialiser Cartouche.
sidebar:
  order: 7
---

**Système**, dans le dock de la console ou par le bouton <kbd>Menu</kbd> de la manette, s'ouvre par-dessus la console. **OK**, ou de nouveau <kbd>Menu</kbd>, la ferme.

![La page Système](../../../../assets/screens/fr-iphone-system.webp)

## Mise en route et signature

**Mise en route** montre les étapes de mise en route de Cartouche, cochées une fois faites. **Signature** dit quand la signature de Cartouche expire et les jours qui restent.

![La signature et son renouvellement automatique](../../../../assets/screens/fr-iphone-system-signature.webp)

Un compte Apple gratuit signe les apps pour sept jours. Le SideStore intégré renouvelle Cartouche tout seul, par WireGuard, avec le tunnel que sa mise en route a ajouté, ou par LocalDevVPN, que Cartouche connecte, s'il est déjà sur l'iPhone :

- à chaque ouverture de Cartouche dans les 3 derniers jours de sa signature ;
- quand vous touchez **Renouveler maintenant**, sans quitter Cartouche ;
- chaque nuit, avec l'automatisation Raccourcis [ci-dessous](#se-renouveler-chaque-nuit).

Avec **Alertes avant expiration** activé, Cartouche vous prévient 24 heures et 6 heures avant l'expiration. Une fois expiré, Cartouche ne s'ouvre plus : réinstallez-le avec l'[Installeur Cartouche](/fr/installer/), par-dessus cette copie, ce qui garde vos jeux et vos sauvegardes.

La session Apple a expiré ? Cartouche se reconnecte tout seul, ou vous le demande, avec **Se reconnecter**.

## Vérifier mon installation

**Vérifier mon installation**, sous **Mise en route**, passe en revue tout ce dont Cartouche a besoin sur cet iPhone, de sa signature à ses mises à jour : le fichier de jumelage, le compte Apple, le tunnel, la mémoire augmentée, vos dossiers de jeux et la place libre. Ce qui ne va pas vient en premier, avec un bouton qui le règle, comme **Ouvrir la mise en route**, **Configurez WireGuard** ou **Obtenir l'Installeur Cartouche**. Tirez la page vers le bas pour vérifier à nouveau.

![Vérifier mon installation, le tunnel de WireGuard encore à configurer](../../../../assets/screens/fr-iphone-check.webp)

**Copier le rapport**, en bas, dit où en est chaque point, jamais votre compte Apple, une adresse ou un nom : collez-le dans votre message quand vous [demandez de l'aide](/fr/help/support/).

## Se renouveler chaque nuit

Une automatisation de Raccourcis renouvelle Cartouche chaque nuit, même s'il reste fermé. iOS ne laisse aucune app la créer à votre place, alors vous la créez une fois :

1. Dans Raccourcis, ouvrez **Automatisation**, puis touchez **+**.
2. Choisissez **Heure de la journée** : 4 h par exemple, une heure où l'iPhone charge et a internet, chaque jour. Choisissez **Exécuter immédiatement**, puis touchez **Suivant**.
3. Touchez **Nouvelle automatisation vide**. WireGuard n'a besoin d'aucune action : avec le **Wi-Fi** activé dans **Activation à la demande**, dans le tunnel de Cartouche, il est connecté dès que l'iPhone est en Wi-Fi. Avec LocalDevVPN, ajoutez d'abord l'action **Enable LocalDevVPN** : elle connecte LocalDevVPN sans l'ouvrir.
4. Ajoutez ensuite **Refresh All Apps**, parmi les actions de Cartouche et non de LiveContainer, puis touchez **OK**.
5. De retour dans Cartouche, touchez **J'ai créé l'automatisation**.

![L'automatisation, comme Raccourcis la montre](../../../../assets/screens/fr-iphone-nightly-renewal.webp)

Cartouche suit chaque exécution : **Renouveler chaque nuit**, sur la page Système, dit si elle est à créer, créée, active ou en échec et pourquoi, et quoi corriger.

:::tip[Avec Tailscale]
iOS ne garde qu'un VPN à la fois : tant que Tailscale est allumé, WireGuard est éteint, et l'automatisation ne peut pas renouveler Cartouche. Laissez Tailscale éteint la nuit. LocalDevVPN éteint Tailscale en se connectant : avec lui, ajoutez en dernier l'action **Connect** de Tailscale dans l'automatisation, et il se rallume tout seul.
:::

## Mises à jour

Cartouche propose ses nouvelles versions par-dessus la console, et les installe lui-même par WireGuard ou LocalDevVPN, sans ordinateur. Il se ferme ensuite : rouvrez-le. Vos jeux, leurs sauvegardes et les réglages de Cartouche restent.

Si une mise à jour s'arrête parce que WireGuard ou LocalDevVPN n'était pas connecté, sa carte le dit et mène au tunnel : connectez-le, et Cartouche relance la mise à jour de lui-même.

Après une mise à jour, Cartouche s'ouvre sur **Nouveautés**, dans votre langue. **Système › Mises à jour** a aussi **Chercher une mise à jour**, et les **Nouveautés** des dernières versions.

![Nouveautés, après une mise à jour](../../../../assets/screens/fr-iphone-whats-new.webp)

## Mémoire

Cartouche obtient la **Mémoire augmentée**, même avec un compte Apple gratuit. **Mémoire** montre la limite qu'iOS donne ici à Cartouche, celle qu'il a donnée au dernier jeu derrière la console, et si la Mémoire augmentée est active. **Pendant une partie** contient **Garder Cartouche ouvert derrière le jeu** ([Jouer](/fr/iphone/playing/#un-jeu-qui-demande-plus-de-mémoire)), **Mettre en pause si la manette se déconnecte** ([Jouer](/fr/iphone/playing/#si-la-manette-se-déconnecte)) et **Garder le son des autres apps**, qui laisse votre musique ou votre podcast continuer sous le son du jeu ([Jouer](/fr/iphone/playing/#votre-musique-ou-votre-podcast)).

## Les fichiers de votre console

Les têtes des Mii, et les Mii que vous avez créés, viennent de votre propre console : Cartouche ne les a pas, et sans elles les Mii d'un jeu n'ont pas de tête. **Système › Fichiers de votre console** les ajoute une fois, et chaque jeu les trouve à son prochain lancement :

- **Les têtes des Mii :** le dossier des données système `0100000000000802` (MiiModel), ou `0400000000000849` sur une Switch 2, tel que les outils de votre console le sortent.
- **Vos Mii :** `MiiDatabase.dat`, dans la sauvegarde du service des Mii, `8000000000000030`.

Touchez **Ajouter des fichiers** et choisissez le dossier ou le ZIP que vous avez copié, ou `MiiDatabase.dat` seul. Cartouche dit ce qui est venu, et ce qui manque ou pourquoi il laisse un fichier de côté, comme les fichiers chiffrés `.nca` de votre console. Ils restent sur cet iPhone, et Cartouche ne les envoie nulle part. **Retirer ces fichiers** les retire de chaque jeu à son prochain lancement. Un jeu construit avant le 13 novembre 2026 ne les lit pas : construisez-le à nouveau.

## Stockage, constructions et Cartouche Cloud

- **[Stockage](/fr/iphone/storage/) :** votre dossier de jeux, votre dossier des sauvegardes et vos endroits.
- **Constructions sur** votre Mac : avec un Mac associé, toutes ses constructions, pilotées depuis l'iPhone ([Votre iPhone et votre Mac](/fr/mac/iphone/)).
- **[Cartouche Cloud](/fr/cloud/iphone/) :** liez cet iPhone à votre compte, et suivez les jeux construits pour vous.

## Mesures de jeu

Après chaque partie, Cartouche envoie ce que nxnative a mesuré pendant que le jeu tournait, comme la fréquence d'images et la mémoire, pour que les jeux tournent mieux sur iPhone, iPad et Mac. Jamais votre compte Apple, le nom de votre iPhone, vos fichiers, les adresses de votre stockage ni le journal du jeu. **Système › Mesures de jeu** montre ce qui est envoyé, le désactive, et efface ce que cet iPhone a envoyé. Voir [Confidentialité](/fr/about/privacy/).

## Signaler un problème

**Signaler un problème** montre un rapport complet de ce qui s'est mal passé, avec le modèle de cet iPhone, les versions et les dernières étapes et erreurs de Cartouche, sans mots de passe, noms ni adresses de serveurs, noms d'utilisateur ni compte Apple. Rien ne quitte l'iPhone tant que vous n'avez pas choisi comment : **Envoyer à Cartouche**, en privé, ou par Messages, Mail ou AirDrop à qui vous aide. Voir [Obtenir de l'aide](/fr/help/support/).

![Signaler un problème](../../../../assets/screens/fr-iphone-report.webp)

## Autres apps installées

Une IPA que vous avez installée et qui n'est pas un jeu nxnative apparaît ici, et pas sur la console. Elle s'ouvre à la place de Cartouche, et peut être désinstallée d'ici.

## Réinitialiser Cartouche

**Réinitialiser Cartouche** efface tout ce que vous avez mis dans Cartouche, vos jeux et leurs sauvegardes ici, vos réglages et votre stockage, vous déconnecte d'Apple et de Cartouche Cloud, puis le relance comme à sa première ouverture, sans ordinateur. Les sauvegardes qui ne sont pas dans votre dossier des sauvegardes sont d'abord nommées, avec **Les envoyer maintenant dans le dossier des sauvegardes**. Ce que contient votre stockage, le certificat et le fichier de jumelage restent.

## Licences

Cartouche est un logiciel libre, construit avec d'autres logiciels libres. **Système › Licences** montre sa licence et mène à son code source, puis liste chacun des logiciels qui le composent : touchez-en un pour lire sa licence et trouver la page de son projet.

## Langue

Cartouche parle anglais, français, espagnol ou allemand : il suit la langue de votre iPhone.
