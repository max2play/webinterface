#!/bin/bash
set -euo pipefail
umask 022
cd "$(dirname -- "$0")/../.."
. /etc/os-release
[[ ${VERSION_CODENAME:-} == trixie && ($ID == debian || $ID == raspbian) ]] || exit 1
packages=(adduser apache2 apache2-utils libapache2-mod-php php-cli php-xml php-curl php-mbstring
    sudo locales lsb-release procps net-tools wireless-tools iw iproute2 curl wget unzip git
    alsa-utils libasound2-plugins libasound2-plugin-equal ffmpeg avahi-daemon squeezelite
    shairport-sync samba smbclient cifs-utils nfs-common ntfs-3g hd-idle nmap)
case ${1:-} in
    --packages) printf '%s\n' "${packages[@]}"; exit ;;
    '') ;;
    *) echo "Usage: $0 [--packages]" >&2; exit 2 ;;
esac
[[ $EUID == 0 && -d /run/systemd/system ]] || { echo "Run as root on a systemd host"; exit 1; }
[[ -f max2play/public/index.php && -f opt/max2play/audioplayer.conf ]] || exit 1
for path in /opt/{max2play,squeezelite,shairport} /var/www/max2play /etc/sudoers.d/max2play /etc/apache2/sites-available/max2play.conf; do
    if [[ -e $path || -L $path ]]; then
        echo "Fresh installs only. Found $path" >&2
        exit 1
    fi
done
export DEBIAN_FRONTEND=noninteractive
apt-get update
apt-get install -y "${packages[@]}"
systemctl disable --now squeezelite.service shairport-sync.service
systemctl enable --now avahi-daemon
if ! id -u m2paudio >/dev/null 2>&1; then
    adduser --system --group --no-create-home --home /nonexistent m2paudio
fi
for lang in de_DE en_GB fr_FR it_IT es_ES ru_RU; do
    sed -i "s/^# $lang.UTF-8 UTF-8$/$lang.UTF-8 UTF-8/" /etc/locale.gen
done
locale-gen
# The legacy admin interface can run root commands. Require a local, authenticated connection.
htpasswd -Bc /etc/apache2/max2play.htpasswd admin
chown root:www-data /etc/apache2/max2play.htpasswd
chmod 640 /etc/apache2/max2play.htpasswd
cp -R max2play /var/www/max2play
cp -R opt/max2play /opt/max2play
chmod -R u=rwX,go=rX /var/www/max2play /opt/max2play
chmod 755 /opt/max2play/*.sh
chown www-data /opt/max2play/dynamic_script.sh
chmod 700 /opt/max2play/dynamic_script.sh
install -d /opt/{squeezelite,shairport}/log
ln -s /usr/bin/squeezelite /opt/squeezelite/squeezelite
ln -s /usr/bin/shairport-sync /opt/shairport/shairport
hostname -s >/opt/max2play/playername.txt
cp /opt/max2play/playername.txt /opt/max2play/playername.txt.sav
sed -i 's/^SQUEEZELITE_PARAMETER=.*/SQUEEZELITE_PARAMETER=-o default -C 5/;s/^SHAIRPORT_PARAMETER=.*/SHAIRPORT_PARAMETER=-d default/' /opt/max2play/audioplayer.conf
printf '\nSYSTEM_USER=m2paudio\n' >>/opt/max2play/audioplayer.conf
cd CONFIG_SYSTEM/trixie
visudo -cf sudoers
install -m 440 sudoers /etc/sudoers.d/max2play
install -m 644 *.service /etc/systemd/system/
systemctl daemon-reload
systemctl enable --now max2play-autostart.service
install -m 644 max2play.conf /etc/apache2/sites-available/
a2enmod rewrite php8.4
a2dissite 000-default
a2ensite max2play
apache2ctl configtest
systemctl restart apache2
echo 'Open http://localhost/ as admin.'
