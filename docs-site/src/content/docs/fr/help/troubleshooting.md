---
title: Dépannage
description: Que faire quand Cartouche ne peut pas se renouveler, qu'un jeu ne s'installe ou ne démarre pas, que votre stockage ne répond pas, ou que votre Mac ne construit pas.
sidebar:
  order: 1
---

Sous chaque erreur, Cartouche dit pourquoi et quoi faire, et **Copier le rapport** donne à qui vous aide ce dont il a besoin. Sur l'iPhone et l'iPad, [**Système › Vérifier mon installation**](/fr/iphone/system/#vérifier-mon-installation) passe en revue tout ce dont Cartouche a besoin, et met un bouton sous ce qui ne va pas. Voici les cas les plus courants.

## Signature et renouvellement

**Cartouche ne s'ouvre plus.** Sa signature a expiré : un compte Apple gratuit signe les apps pour sept jours, et Cartouche n'a pas été ouvert dans ses 3 derniers jours, ni renouvelé la nuit. Réinstallez-le avec l'[Installeur Cartouche](/fr/installer/), par-dessus cette copie, avec le même compte Apple : vos jeux et vos sauvegardes restent. Créez ensuite l'[automatisation de la nuit](/fr/iphone/system/#se-renouveler-chaque-nuit).

**L'accueil dit « Le certificat ne marche plus. »** iOS ne l'accepte plus, peut-être après une installation depuis un autre ordinateur. Reconnectez-vous avec votre compte Apple : Cartouche en prend un nouveau.

**L'accueil dit « Configurez WireGuard. »** Cartouche se renouvelle par le tunnel de WireGuard, qu'il n'a encore jamais vu marcher sur cet iPhone. Touchez cette ligne : la page qu'elle ouvre dit si le tunnel est connecté, et comment ajouter le tunnel de Cartouche puis l'allumer dans WireGuard. La ligne disparaît dès que le tunnel a marché une fois.

**Apple dit que la session a expiré.** Cartouche ne peut plus se renouveler ni se mettre à jour tant que vous ne vous êtes pas reconnecté : choisissez **Se reconnecter** sur la page Système, avec le même compte Apple. Vos jeux et vos sauvegardes restent.

**Cartouche dit « Aucun identifiant Apple n'est connecté : Cartouche ne peut pas se renouveler. »** Vous avez supprimé Cartouche puis l'avez réinstallé, ou c'est votre deuxième iPhone ou iPad : le trousseau, qu'iCloud partage entre eux, garde votre compte Apple, mais Cartouche n'est pas connecté ici. Il se connecte alors tout seul, une fois, quand son tunnel est allumé, et Apple peut vous demander un code. S'il ne le fait pas, connectez-vous dans **Système › Mise en route**, avec le même compte Apple : d'ici là, Cartouche ne peut ni se renouveler ni se mettre à jour. Vos jeux continuent de marcher.

**Apple répond « Your account information was entered incorrectly » (-20970).** Vérifiez le compte Apple et le mot de passe que vous avez saisis. Si Cartouche est antérieur à la 0.25.0 (**Version**, sur la page Système), ils ne sont pas en cause : depuis le 25 décembre 2026, Apple refuse toute connexion de ces versions, et elles ne peuvent pas se mettre à jour sans se connecter. Réinstallez Cartouche par-dessus cette copie avec le dernier [Installeur Cartouche](/fr/installer/), avec le même compte Apple : vos jeux et vos sauvegardes restent.

**Apple demande un mot de passe pour application.** N'en créez pas : il ne fonctionne pas dans Cartouche. Reconnectez-vous avec le mot de passe de votre compte Apple : souvent, l'essai suivant passe. Si Apple en demande encore un, réessayez le lendemain.

**Apple a révoqué le certificat.** Le plus souvent, une autre app ou un autre ordinateur en a pris un nouveau avec le même compte Apple. Cartouche ne peut plus se renouveler avec : réinstallez Cartouche par-dessus cette copie avec l'Installeur Cartouche, avec le même compte Apple.

**Une partie de l'app manque.** Cartouche le dit quand il se connecte, se renouvelle ou se met à jour. Réinstallez-le par-dessus cette copie avec l'Installeur Cartouche, qui la remet. Si votre propre SideStore a installé Cartouche, touchez plutôt **Réinstaller depuis SideStore**, et choisissez **Keep App Extensions (Use Main Profile)** quand SideStore le demande.

**Cartouche dit que son IPA pour SideStore a été installée sans son groupe d'apps.** Certaines apps de signature retirent le groupe d'apps dont la connexion de Cartouche a besoin. Installez plutôt Cartouche avec l'[Installeur Cartouche](/fr/installer/) depuis un ordinateur, ou, avec votre app de signature, signez l'IPA pour votre propre certificat, `Cartouche-<version>-Own-Certificate.ipa`, depuis les versions de Cartouche sur GitHub.

**Le fichier de jumelage manque.** Dans l'Installeur Cartouche, **Remettre le fichier de jumelage dans Cartouche**.

**AltStore a installé Cartouche.** AltStore ne donne à Cartouche ni le fichier de jumelage ni son certificat. Réinstallez Cartouche par-dessus cette copie avec l'[Installeur Cartouche](/fr/installer/), avec le compte Apple d'AltStore : vos jeux et vos sauvegardes restent.

**Le renouvellement n'a pas abouti.** Vérifiez que WireGuard est connecté, le tunnel de Cartouche allumé, ou que LocalDevVPN peut se connecter si vous l'avez, puis **Renouveler maintenant** sur la page Système, qui dit pourquoi il a échoué.

![Un renouvellement en échec, sur la page Système](../../../../assets/screens/fr-iphone-system-renewal-failed.webp)

**L'automatisation de la nuit ne s'exécute pas.** **Renouveler chaque nuit**, sur la page Système, dit ce qu'il a vu. Dans Raccourcis, vérifiez que l'automatisation est toujours là, active, réglée sur **Exécuter immédiatement**, à une heure où l'iPhone charge et a internet, et qu'elle lance **Refresh All Apps**, celle de Cartouche et non de LiveContainer. Avec WireGuard, vérifiez que le **Wi-Fi** est activé dans **Activation à la demande**, dans le tunnel de Cartouche ; avec LocalDevVPN, que **Enable LocalDevVPN** vient avant **Refresh All Apps**.

## Les jeux

**Un jeu ne s'installe pas : pas assez de place.** Cartouche dit combien le jeu prend et combien il reste. Libérez de la place, puis réinstallez-le.

**L'installation n'est pas allée au bout.** Cartouche s'est fermé avant que le jeu soit installé, et ce qui en était copié est effacé. Relancez l'installation, sans fermer Cartouche dans le sélecteur d'apps avant la fin. Pour mettre fin vous-même à une installation, touchez **Arrêter** sous l'avancement.

**L'IPA est abîmée.** Elle s'arrête trop tôt, ou un fichier a changé depuis sa création, comme quand une copie s'arrête avant la fin. Recopiez-la depuis là où elle a été construite.

**Cartouche dit que le fichier est votre copie du jeu, ou n'est pas une IPA.** Cartouche installe un jeu depuis son IPA, que nxnative crée à partir de votre propre copie du jeu. Touchez **Comment avoir un jeu** dans le message : votre Mac la construit avec Cartouche ou, sans Mac, Cartouche Cloud s'en charge. Voir [Votre premier jeu](/fr/start/first-game/). Un ZIP qui contient une IPA se décompresse d'abord : touchez-le dans Fichiers, puis importez l'IPA.

**Le jeu a été construit sans les fichiers du jeu.** Touchez **Choisir le romfs.img** dans le message et choisissez dans Fichiers le `romfs.img` que nxnative a écrit avec cette IPA : l'installation continue avec lui. Ou mettez-le à côté de son IPA dans votre dossier de jeux, puis installez le jeu depuis là.

**Un jeu a planté.** Il s'est arrêté sur une erreur, la sienne ou celle de nxnative : relancez-le. Si cela se reproduit, reconstruisez-le avec le dernier nxnative, dans Cartouche pour Mac ([Quand nxnative améliore vos jeux](/fr/mac/builder/#quand-nxnative-améliore-vos-jeux)) ou sur Cartouche Cloud ([Construire un jeu](/fr/cloud/#construire-un-jeu)) : c'est souvent ce qui le répare. S'il plante encore, envoyez à qui vous aide le rapport, avec **Copier le rapport** dans le message, et le journal du jeu, avec **Partager le journal** sur sa fiche.

**Le jeu se ferme au lancement depuis sa dernière construction.** Le nxnative de cette construction le fait peut-être planter. Dès que les parties des joueurs de Cartouche le montrent, Cartouche pour Mac écrit **Plante au démarrage** sur le jeu : reconstruisez-le là, puis mettez-le à jour sur votre iPhone. Voir [Quand nxnative améliore vos jeux](/fr/mac/builder/#quand-nxnative-améliore-vos-jeux).

**Le jeu se ferme au lancement, sur un iPhone 15 ou plus ancien.** nxnative demande une puce graphique qui lit les textures BC. Cartouche pour Mac construit vos jeux avec nxnative-nobc pour un tel iPhone une fois associé : voir [Construire pour chacun de vos iPhone](/fr/mac/builder/#construire-pour-chacun-de-vos-iphone). Sur Cartouche Cloud, renvoyez le jeu pour un iPhone 11 à 15 ([Construire un jeu](/fr/cloud/#construire-un-jeu)).

**iOS a fermé le jeu.** Près de sa limite de mémoire derrière la console, le jeu démarre ensuite à la place de Cartouche, avec toute la mémoire de Cartouche. La fiche du jeu dit s'il convient à votre iPhone. Sinon, votre progression est gardée jusqu'à sa dernière sauvegarde.

**Un jeu n'a pas de bouton Home.** À l'écran, le bouton se cache après quelques secondes : touchez là où il était, en bas au milieu. S'il ne revient pas, sauvegardez votre partie, puis fermez Cartouche depuis le sélecteur d'app et rouvrez-le. Un jeu qui démarre à la place de Cartouche a aussi ce bouton, mais **Revenir à Cartouche** ferme alors le jeu : voir [Un jeu qui demande plus de mémoire](/fr/iphone/playing/#un-jeu-qui-demande-plus-de-mémoire).

**Le jeu n'est pas signé.** Signez-le de nouveau en le relançant ; si cela échoue encore, réinstallez-le depuis son IPA.

## Le stockage

**Un endroit est hors ligne.** Il ne répond pas depuis là où se trouve l'iPhone. Chez vous, vérifiez son adresse et que l'iPhone est sur votre Wi-Fi ou votre VPN. Ailleurs, allumez Tailscale. Vos jeux se jouent comme toujours, et vos sauvegardes attendent.

![Un endroit qui ne répond pas](../../../../assets/screens/fr-iphone-home-offline.webp)

**Tailscale est éteint.** WireGuard ou LocalDevVPN l'a éteint en se connectant, car iOS ne garde qu'un VPN à la fois : ouvrez Tailscale pour le rallumer. Avec LocalDevVPN, ajoutez son action **Connect** à l'automatisation de la nuit.

**Google Drive demande de se reconnecter.** Tant que votre projet Google Cloud est en test, Google met fin à la connexion après 7 jours : **Se reconnecter à Google** sur la page Stockage.

**Cartouche ne trouve pas votre Mac.** Sur le Mac, ouvrez Cartouche, avec **Partager avec Cartouche sur l'iPhone** activé. Sur l'iPhone, autorisez Cartouche dans **Réglages › Confidentialité et sécurité › Réseau local**. Soyez sur le même Wi-Fi, ou branchez l'iPhone au Mac.

**Le Mac ne trouve pas son dossier des jeux.** Il est sur un disque qui n'est plus branché au Mac, ou sur un NAS que le Mac a perdu. Rebranchez le disque. Un NAS revient tout seul quand votre iPhone demande vos jeux au Mac ; sinon, vérifiez qu'il est allumé, puis cliquez sur **Reconnecter le NAS** dans la **Bibliothèque** du Builder. Si vous avez déplacé le dossier, choisissez-le à nouveau dans Cartouche sur le Mac, dans **Réglages › Dossiers**. Votre bibliothèque garde ses jeux en attendant.

## Cartouche pour Mac

**macOS ne peut pas vérifier l'app.** La première fois seulement : **Réglages Système › Confidentialité et sécurité**, puis **Ouvrir quand même** à côté de Cartouche.

**Une construction échoue.** L'erreur sous le jeu, dans **Constructions**, dit quoi faire : libérer de la place sur un disque plein, recopier depuis votre console des fichiers du jeu abîmés, choisir des `prod.keys` plus récentes, ajouter une mise à jour qui manque à vos dumps, ou mettre à jour Xcode depuis **Outils du Mac**. Un jeu dont la construction a échoué est réessayé quand nxnative, ses fichiers ou vos `prod.keys` changent ; **Construire à nouveau** réessaie tout de suite.

## Toujours bloqué ?

Voir [Obtenir de l'aide](/fr/help/support/).
