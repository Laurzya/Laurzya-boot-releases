#!/bin/bash
# Laurzya Linux : envoie l'ISO validee dans l'espace de stockage Cloudflare R2, puis la relit pour comparer son empreinte.
# Sur le SERVEUR : sudo bash envoyer-iso.sh     (peut etre relance sans risque)
# La cle est demandee a l'ecran : elle n'est ni affichee, ni enregistree. Rien n'est rendu public ici.
set -u; export LC_ALL=C.UTF-8
SHA=${SHA:-6f5c04b8fc54b018087a9ccdd63ebb085be42b15c19b56188f025b91249dd07a}
NOM=${NOM:-laurzya-linux-1.0-ananas-amd64.iso}
ESPACE=${ESPACE:-laurzya-iso}
SORTIE=${SORTIE:-/srv/laurzya-iso/output}
[ "$(id -u)" = 0 ] || { echo "Lance-moi avec sudo."; exit 1; }
echo "== 1/4 L'ISO sur le serveur"
ISO=
for f in "$SORTIE"/*.iso; do
    [ -f "$f" ] && echo "$SHA  $f" | sha256sum -c --status - 2>/dev/null && { ISO=$f; break; }
done
[ -n "$ISO" ] || { echo "PROBLEME : l'ISO validee n'est pas dans $SORTIE. Rien n'a ete envoye."; exit 1; }
echo "OK      $(basename "$ISO") ($(du -h "$ISO" | cut -f1)), empreinte juste"
command -v rclone >/dev/null || { apt-get update -qq; DEBIAN_FRONTEND=noninteractive apt-get install -y -qq rclone >/dev/null 2>&1; } >/dev/null 2>&1
command -v rclone >/dev/null || { echo "PROBLEME : l'outil d'envoi (rclone) ne s'installe pas."; exit 1; }

echo "== 2/4 La cle Cloudflare (colle, puis Entree)"
read -r -p "Adresse (endpoint, commence par https://) : " A
A=$(printf %s "$A" | tr -d '[:space:]'); A=${A%/}; A=${A%/"$ESPACE"}
MOTIF=${MOTIF:-'^https://[0-9a-f]{32}(\.[a-z]+)?\.r2\.cloudflarestorage\.com$'}
[[ $A =~ $MOTIF ]] || { echo "PROBLEME : ce n'est pas l'adresse attendue (https://....r2.cloudflarestorage.com). Rien n'a ete envoye."; exit 1; }
read -r -s -p "Access Key ID (rien ne s'affiche, c'est normal) : " K; echo
read -r -s -p "Secret Access Key (rien ne s'affiche, c'est normal) : " S; echo
K=$(printf %s "$K" | tr -d '[:space:]'); S=$(printf %s "$S" | tr -d '[:space:]')
[ -n "$K" ] && [ -n "$S" ] || { echo "PROBLEME : une des deux cles est vide."; exit 1; }
# NO_HEAD : le rclone de Debian 13 demande sinon une « version » du fichier, que R2 ne connait pas (erreur 501)
export RCLONE_CONFIG=/dev/null RCLONE_CONFIG_R2_TYPE=s3 RCLONE_CONFIG_R2_PROVIDER=Cloudflare RCLONE_CONFIG_R2_REGION=auto RCLONE_CONFIG_R2_ACL=private \
       RCLONE_CONFIG_R2_NO_CHECK_BUCKET=true RCLONE_CONFIG_R2_NO_HEAD=true RCLONE_CONFIG_R2_ENDPOINT="$A" RCLONE_CONFIG_R2_ACCESS_KEY_ID="$K" RCLONE_CONFIG_R2_SECRET_ACCESS_KEY="$S"
unset K S
R="r2:$ESPACE"
E=$(rclone lsf "$R" --retries 1 2>&1 >/dev/null) || { echo "PROBLEME : Cloudflare refuse la cle ou l'espace $ESPACE n'existe pas. Rien n'a ete envoye."; echo "$E" | grep -oE 'AccessDenied|InvalidAccessKeyId|SignatureDoesNotMatch|NoSuchBucket|Unauthorized|StatusCode: [0-9]+|no such host' | sort -u; exit 1; }
echo "OK      cle acceptee"

echo "== 3/4 Envoi (quelques minutes, ne ferme pas la fenetre)"
ICI=$(stat -c %s "$ISO"); LA=$(rclone lsf "$R" --format ps --separator ' ' | awk -v n="$NOM" '$1==n {print $2}')
if [ "$LA" = "$ICI" ]; then echo "DEJA    l'ISO est deja chez Cloudflare, elle n'est pas renvoyee"
else
    rclone copyto "$ISO" "$R/$NOM" --s3-chunk-size 64M --s3-upload-concurrency 4 --s3-upload-cutoff 64M --progress --stats-one-line --stats 5s ||
        { echo; echo "PROBLEME : envoi interrompu. Relance la meme commande."; exit 1; }
    echo; echo "OK      ISO envoyee"
fi
echo "$SHA  $NOM" | rclone rcat "$R/$NOM.sha256" || { echo "PROBLEME : empreinte non envoyee. Relance la meme commande."; exit 1; }

echo "== 4/4 Relecture du fichier chez Cloudflare (quelques minutes)"
LU=$(rclone cat "$R/$NOM" | sha256sum | cut -d' ' -f1)
if [ "$LU" = "$SHA" ]; then
    echo "OK      le fichier chez Cloudflare est identique a l'ISO validee"
    echo "Dans l'espace $ESPACE :"; rclone lsf "$R" --format ps --separator '  ' | sed 's/^/  /'
    echo "ENVOI REUSSI"
else
    echo "PROBLEME : le fichier chez Cloudflare est different. Relance la meme commande."
    rclone deletefile "$R/$NOM"; exit 1
fi
