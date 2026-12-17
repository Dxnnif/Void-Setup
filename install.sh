#!/bin/bash

#XFCE + dependences ---
sudo xbps-install -S
sudo xbps-install -y xfce4 xfce4-plugins dbus elogind polkit lightdm lightdm-gtk3-greeter

#complete pipewire!
sudo xbps-install -y pipewire wireplumber alsa-pipewire libjack-pipewire libspa-bluetooth pulseaudio-utils pavucontrol

#configuration for pipewire ---
sudo mkdir -p /etc/pipewire/pipewire.conf.d

sudo ln -sf /usr/share/examples/wireplumber/10-wireplumber.conf \
/etc/pipewire/pipewire.conf.d/

sudo ln -sf /usr/share/examples/pipewire/20-pipewire-pulse.conf \
/etc/pipewire/pipewire.conf.d/

#alsa integration ---
sudo mkdir -p /etc/alsa/conf.d

sudo ln -sf /usr/share/alsa/alsa.conf.d/50-pipewire.conf \
/etc/alsa/conf.d/

sudo ln -sf /usr/share/alsa/alsa.conf.d/99-pipewire-default.conf \
/etc/alsa/conf.d/

#enable system services ---
sudo ln -s /etc/sv/dbus /var/service/
sudo ln -s /etc/sv/elogind /var/service/
sudo ln -s /etc/sv/lightdm /var/service/