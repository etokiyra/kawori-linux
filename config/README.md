# Reference configuration

These files are examples and documentation. The installed defaults live in
`packages/kawori-base/files/` and `packages/kawori-services/files/`.

## NetworkManager

`packages/kawori-base/files/NetworkManager/20-kawori.conf` sets internal DHCP
and disables Wi-Fi powersave. To switch to the iwd backend later:

```ini
# /etc/NetworkManager/conf.d/20-kawori-wifi.conf
[device]
wifi.backend=iwd
```

Then enable the service:

```sh
sudo rc-update add iwd default
sudo rc-service iwd start
```

## PipeWire / WirePlumber

This is a **user** session, not an OpenRC system service. Use
`kawori-session <wm>` from a display manager/session file, or start the desktop
normally (XDG autostart is installed by `kawori-session`).

Check:

```sh
pgrep -a pipewire
pgrep -a wireplumber
wpctl status
```

## Display managers

- XFCE/Cinnamon/MATE/LXQt/dwm: LightDM.
- Plasma: SDDM.
- niri/Hyprland/dwl: greetd + tuigreet.

Examples are in `config/desktop/`. The installer should generate these; they are
not installed verbatim for every profile.
