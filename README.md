<img src="Support/AppIcon.svg" width="112" alt="">

# NoSleep

NoSleep stops your Mac from going to sleep. It's a small menubar app: pick how long, click once, and your Mac stays awake, even on battery with the lid closed.

Use it when a download, build, backup or remote session has to finish while you're away.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="assets/panel-dark.png">
  <img src="assets/panel-light.png" width="640" alt="The NoSleep panel switched off, and awake for four hours with its settings open">
</picture>

## Features

- **Works with the lid closed.** No charger, external display or keyboard needed.
- **Timer.** From 15 minutes to 8 hours, or until you turn it off. The time left shows in the menubar.
- **Stops by itself.** Normal sleep returns when the timer ends, the battery drops to 20% or the Mac gets too hot.
- **Cleans up after itself.** Quitting restores normal sleep, and so does a crash or force quit.
- **Turns on for you.** When it opens or when you plug in, if you want that. A click on the icon works too.
- **Native look.** Liquid Glass, in light and dark mode.

## Install

NoSleep needs macOS 26 or later. The download is for Apple silicon.

1. Download the `.dmg` from the [latest release](../../releases/latest) and open it.
2. Drag NoSleep onto the Applications folder, then open it from there.
3. macOS blocks it the first time, because the app isn't notarized by Apple. Go to **System Settings > Privacy & Security** and click **Open Anyway**.

Or build it from source with [`just`](https://just.systems) and Swift 6.2 or later:

```sh
just install
```

This puts NoSleep in `~/Applications` and opens it.

## Use

1. Click the moon in the menubar. If you can't see it, look behind the `«`.
2. Pick a duration.
3. Turn on the switch at the top. The moon turns into a sun, and the line under the switch says whether you can close the lid. A sun with a warning sign means it works only with the lid open, or that it couldn't turn off. Open the panel to see which.

Turn the switch off to stop early. Picking another duration while awake restarts the timer.

Everything else is under **Settings**:

| Setting | What it does |
| --- | --- |
| **Stay awake with lid closed** | Keeps the Mac awake when you close it. If off, it stays awake only while open |
| **Keep screen on** | Stops the screen from turning off too |
| **Launch at login** | Opens NoSleep when you log in |
| **Turn on at launch** | Starts keeping the Mac awake as soon as NoSleep opens |
| **Turn on when plugged in** | Starts when you connect the charger |
| **Turn off when unplugged** | Stops when you disconnect the charger |
| **Notify when it stops** | Tells you when the timer, battery, heat or unplugging ended it, or if it couldn't turn off |
| **Click icon to turn on or off** | One click switches it. Right-click the icon to open the panel |
| **Colored menubar icon** | Makes the sun orange |

> [!WARNING]
> A closed Mac that is awake still makes heat. Don't leave it running in a bag or sleeve.

## Permission

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="assets/permission-dark.png">
  <img src="assets/permission-light.png" width="300" align="right" alt="The NoSleep panel asking for permission, with Not now and Allow buttons">
</picture>

macOS lets only an administrator change what happens when the lid closes. The first time, click **Allow…** and enter your password in the macOS prompt. NoSleep never sees the password. Until then NoSleep still works, but only with the lid open. **Not now** turns off **Stay awake with lid closed**.

This adds one rule, `/etc/sudoers.d/nosleep`. It lets your user account run exactly two commands without a password: turn lid-closed sleep off, and turn it back on. Other programs running under your account can use those two commands as well.

To take the permission back, turn NoSleep off and choose **Settings > Remove lid-closed permission…**.

<br clear="right">

<details>
<summary>Using nix-darwin?</summary>

You can declare the rule in your configuration instead:

```nix
security.sudo.extraConfig = ''
  <user> ALL=(root) NOPASSWD: /usr/bin/pmset -a disablesleep 0, /usr/bin/pmset -a disablesleep 1
'';
```

</details>

## Updates

NoSleep asks GitHub for the latest version when it opens and once a day after that. A dot next to **About NoSleep** means there is a new one; open it and click **Download**. NoSleep never installs updates by itself.

The request carries nothing about you or your Mac beyond what any web request does. To stop it, open **About NoSleep** and turn off **Check automatically**. NoSleep makes no other connections.

## How it works

NoSleep asks macOS not to sleep when idle, the same way `caffeinate` does. For a closed lid it also turns on the `disablesleep` setting through `pmset`, then checks that macOS applied it.

That setting stays on until something turns it off, so a small helper process waits in the background and restores sleep if NoSleep crashes. If the helper is stopped too, or the Mac loses power, NoSleep restores sleep the next time it opens.

Battery level, heat and the timer are checked every 30 seconds. NoSleep also tells you if another program changes the same setting.

**Known limits**

- Apple doesn't document `disablesleep`, so a macOS update could change it.
- If NoSleep freezes without quitting, the helper can't tell, and the Mac stays awake until you force quit it.

## If your Mac won't sleep

Open NoSleep and turn it off. If the app is gone, run:

```sh
sudo pmset -a disablesleep 0
```

## Uninstall

1. Turn NoSleep off.
2. Choose **Settings > Remove lid-closed permission…**, then quit.
3. Delete NoSleep from your Applications folder.

If you deleted the app first, remove the rule by hand:

```sh
sudo pmset -a disablesleep 0
sudo rm -f /etc/sudoers.d/nosleep
```

## License

[MIT](LICENSE)
