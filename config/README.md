# Reference configuration

These files are examples and documentation. The installed defaults live in
`packages/kawori-base/files/` and `packages/kawori-rice/files/`.

## NetworkManager

`packages/kawori-base/files/NetworkManager/20-kawori.conf` sets the internal
DHCP client and disables Wi-Fi powersave. To switch to the iwd backend later,
install `iwd`, enable its OpenRC service, and add:

```ini
# /etc/NetworkManager/conf.d/20-kawori-wifi.conf
[device]
wifi.backend=iwd
```

## PipeWire / WirePlumber

This is a **user-session** service, not an OpenRC system service. On a full
desktop it starts through `/etc/xdg/autostart/kawori-audio.desktop`. For a
manual session, run:

```sh
kawori-session <your-command>
```

Check:

```sh
pgrep -a pipewire
pgrep -a wireplumber
wpctl status
```

## Display managers

- XFCE/Cinnamon/MATE/LXQt: LightDM.
- Plasma: SDDM.
- Hyprland: greetd with tuigreet.
- COSMIC: greetd with cosmic-greeter.

Examples for autologin are in `config/desktop/`. Both files use the
placeholder user `CHANGEME`; replace it with the real desktop user's name
before copying the file into place (`autologin-user=` for LightDM,
`User=` for SDDM). The installer writes the matching `user-session` and
`session-wrapper=/usr/bin/kawori-lightdm-session` for LightDM, and the greetd
configs for Hyprland and COSMIC. It does not enable autologin.
