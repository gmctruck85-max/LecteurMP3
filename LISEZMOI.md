# Lecteur MP3 pour iPhone

Petite app iPhone (SwiftUI) qui joue des MP3 choisis dans Fichiers ou iCloud Drive.
Les chansons sont copiées dans l'app, la musique continue en arrière-plan et
écran barré, et les boutons de l'écran verrouillé et des écouteurs fonctionnent.

## Compiler sans Mac

GitHub compile l'app sur un Mac dans le nuage à chaque envoi (push) sur `main`.
Le fichier `LecteurMP3.ipa` (non signé) se trouve ensuite dans l'onglet Actions,
dans la section Artifacts du dernier build.

## Installer sur l'iPhone (compte Apple gratuit)

1. Sur l'ordi Linux : installer `usbmuxd`, puis iloader (https://iloader.app ou son GitHub).
2. Brancher l'iPhone en USB, le déverrouiller, toucher « Faire confiance ».
3. Dans iloader : se connecter avec l'identifiant Apple, puis « Install SideStore ».
4. Sur l'iPhone : activer le mode développeur si iOS le demande, puis faire confiance
   au profil dans Réglages > Général > VPN et gestion de l'appareil.
5. Installer LocalDevVPN depuis l'App Store (SideStore s'en sert pour resigner les apps).
6. Ouvrir SideStore, onglet Mes apps, bouton +, choisir `LecteurMP3.ipa`.

Avec un compte gratuit, l'app doit être resignée aux 7 jours : ouvrir SideStore,
LocalDevVPN activé, et toucher le bouton de rafraîchissement.
