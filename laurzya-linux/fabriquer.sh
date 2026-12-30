#!/bin/bash
# Laurzya Linux : fabrique l'ISO sur le serveur. Une seule commande, a relancer pour voir ou ca en est.
#   sudo bash fabriquer.sh <mot de passe>          lance la fabrication, ou montre son avancement
#   sudo bash fabriquer.sh <mot de passe> refaire  recommence, meme si elle est deja faite
set -u
ICI=https://raw.githubusercontent.com/Laurzya/Laurzya-boot-releases/main/laurzya-linux
RACINE=/srv/laurzya-iso; P=$RACINE/laurzya-linux-build; SORTIE=$RACINE/output; J=$RACINE/fabrication.log; U=laurzya-iso
[ "$(id -u)" = 0 ] || { echo "Lance-moi avec sudo."; exit 1; }
[ -n "${1:-}" ] || { echo "Il manque le mot de passe a la fin de la commande."; exit 1; }
V=$(curl -fsSL "$ICI/version.txt") || { echo "Pas de connexion a GitHub : reessaie dans une minute."; exit 1; }
SHA=${V##* }; NUM=${V%% *}
etat() { systemctl is-active "$U" 2>/dev/null; }
if [ "$(etat)" = active ]; then
    echo "EN COURS, commencee il y a $(( ($(date +%s) - $(stat -c %Y "$RACINE/.debut")) / 60 )) minutes. Etape :"
    grep -aE '== |lb (chroot|binary)_[a-z-]+' "$J" | tail -n 2 | sed 's/\x1b\[[0-9;]*m//g'
    echo "Rien a faire. Relance cette commande plus tard."; exit 0
fi
if [ "${2:-}" != refaire ] && [ "$(cat "$RACINE/.faite" 2>/dev/null)" = "$NUM" ]; then
    I=$(cat "$RACINE/.iso"); echo "ISO PRETE ($NUM) : $I ($(du -h "$I" | cut -f1))"; cat "$I.sha256"; exit 0
fi
if [ "${2:-}" != refaire ] && [ "$(cat "$RACINE/.ratee" 2>/dev/null)" = "$NUM" ]; then
    echo "LA FABRICATION A ECHOUE. Copie ces lignes :"; tail -n 25 "$J" | sed 's/\x1b\[[0-9;]*m//g'; exit 1
fi
echo "== 1/3 Outils"
export DEBIAN_FRONTEND=noninteractive
apt-get install -y -qq live-build debootstrap xorriso squashfs-tools curl python3 gnupg openssl grub-pc-bin grub-efi-amd64-bin mtools dosfstools isolinux syslinux-common syslinux-utils >/dev/null || { echo "ERREUR : outils non installes"; exit 1; }
LIBRE=$(df -BG --output=avail "$RACINE" 2>/dev/null | tail -1 | tr -dc 0-9)
[ "${LIBRE:-0}" -ge 30 ] || { echo "ERREUR : il faut 30 Go libres, il y en a ${LIBRE:-?}."; df -h "$RACINE"; exit 1; }
echo "== 2/3 Projet $NUM"
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
curl -fsSL "$ICI/projet.bin" -o "$T/p" && echo "$SHA  $T/p" | sha256sum -c --quiet || { echo "ERREUR : projet mal telecharge, relance la commande."; exit 1; }
PASSE="$1" openssl enc -d -aes-256-cbc -pbkdf2 -pass env:PASSE -in "$T/p" -out "$T/p.tar.gz" 2>/dev/null && tar tzf "$T/p.tar.gz" >/dev/null 2>&1 || { echo "ERREUR : mot de passe incorrect."; exit 1; }
if mount | grep -q " $P/"; then echo "ERREUR : une ancienne fabrication n'est pas terminee. Copie ceci :"; mount | grep " $P/"; exit 1; fi
if [ -d "$P" ]; then rm -rf "$RACINE/ancien-projet"; mv "$P" "$RACINE/ancien-projet"; rm -rf --one-file-system "$RACINE/ancien-projet"/{chroot,binary,cache,.build}; fi
tar xzf "$T/p.tar.gz" -C "$RACINE" && [ -x "$P/build.sh" ] || { echo "ERREUR : projet incomplet"; exit 1; }
echo "== 3/3 Lancement"
rm -f "$RACINE"/.faite "$RACINE"/.ratee; touch "$RACINE/.debut"
cat > "$RACINE/lance.sh" <<L
#!/bin/bash
cd $P && ./build.sh > $J 2>&1; C=\$?
I=\$(ls -1t $SORTIE/*.iso 2>/dev/null | head -n1)
if [ \$C = 0 ] && [ -f "\$I" ]; then
    # ISO reussie : les anciennes s'en vont (rien d'autre n'est touche dans ce dossier)
    for f in $SORTIE/laurzya-linux-*-amd64.iso; do [ "\$f" = "\$I" ] || rm -f "\$f" "\$f.sha256"; done
    echo "\$I" > $RACINE/.iso; echo $NUM > $RACINE/.faite
else echo $NUM > $RACINE/.ratee; fi
L
systemctl reset-failed "$U" 2>/dev/null
systemd-run --quiet --unit="$U" --setenv=HOME=/root --setenv=LAURZYA_OUT=$SORTIE --property=Nice=10 bash "$RACINE/lance.sh" || { echo "ERREUR au lancement"; exit 1; }
echo "C'EST PARTI. Compte 30 a 60 minutes. Tu peux fermer la fenetre, ca continue tout seul."
echo "Pour voir ou ca en est : relance exactement la meme commande."
