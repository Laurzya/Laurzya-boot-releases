# Laurzya Boot

Créateur de clé USB multiboot de la gamme [Laurzya](https://laurzya.com) : une seule clé pour démarrer
Debian, Fedora, Linux Mint, Ubuntu MATE, CachyOS, GParted… ou tes propres ISO. Debian, Fedora, Windows, FreeBSD et OpenBSD.

Dernière version : **1.3.1** (français, anglais, espagnol ; Debian, Fedora, FreeBSD, OpenBSD). Windows 10 / 11 reste en 1.2.5 pour l'instant.
L'application propose ensuite ses mises à jour, sauf sous OpenBSD.

**Debian / Laurzya Linux**
```
wget https://raw.githubusercontent.com/Laurzya/Laurzya-boot-releases/main/laurzya-boot_latest_amd64.deb
sudo apt install ./laurzya-boot_latest_amd64.deb
```

**Windows 10 / 11** : [laurzya-boot_latest_x64-setup.exe](https://raw.githubusercontent.com/Laurzya/Laurzya-boot-releases/main/laurzya-boot_latest_x64-setup.exe)
(installateur non signé : SmartScreen > Informations complémentaires > Exécuter quand même).

**Fedora**
```
wget https://raw.githubusercontent.com/Laurzya/Laurzya-boot-releases/main/laurzya-boot-latest.x86_64.rpm
sudo dnf install ./laurzya-boot-latest.x86_64.rpm
```

## FreeBSD 15.1 et OpenBSD 8.0

> **Pas encore essayé avec une vraie clé USB, ni avec une vraie ISO Windows.** Les essais ont été faits avec des clés simulées.
> Utilise une clé que tu peux effacer.
>
> **Not yet tested with a real USB stick, nor with a real Windows ISO.** Only simulated sticks were used. Use a stick you can erase.

**FreeBSD 15.1**
```
fetch https://raw.githubusercontent.com/Laurzya/Laurzya-boot-releases/main/1.3.0/laurzya-boot-1.3.0-freebsd-amd64.pkg
su -m root -c "pkg install -y webkit2-gtk_41 gtk3 xdg-utils polkit && pkg add -f laurzya-boot-1.3.0-freebsd-amd64.pkg"
```

**OpenBSD 8.0** (paquet non signé)
```
ftp https://raw.githubusercontent.com/Laurzya/Laurzya-boot-releases/main/1.3.0/laurzya-boot-1.3.0.tgz
su root -c "pkg_add -r -D unsigned ./laurzya-boot-1.3.0.tgz"
```

Moteur de démarrage : Ventoy (GPL v3), téléchargé par l'application depuis son dépôt officiel. © 2026 Laurzya.
