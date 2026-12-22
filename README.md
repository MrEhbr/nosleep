<img src="Support/AppIcon.svg" width="112" alt="">

# NoSleep

NoSleep stops your Mac from going to sleep. It's a small menubar app: pick how long, click once, and your Mac stays awake, even on battery with the lid closed.

Use it when a download, build, backup or remote session has to finish while you're away.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="assets/panel-dark.png">
  <img src="assets/panel-light.png" width="720" alt="The NoSleep panel switched off, and awake with four hours on the timer">
</picture>

## Features

- **Works with the lid closed.** No charger, external display or keyboard needed.
- **Timer.** From 15 minutes to 8 hours, or until you turn it off. The time left shows in the menubar.
- **Stops by itself.** Normal sleep returns when the timer ends, the battery drops to 20% or the Mac gets too hot.
- **Cleans up after itself.** Quitting restores normal sleep, and so does a crash or force quit.
- **Nothing hidden.** The panel shows the commands that match your settings.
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
3. Click **Click to stay awake**. The moon turns into a sun, and you can close the lid.

Click the big button again to stop early. Picking another duration while awake restarts the timer.

| Option | What it does |
| --- | --- |
| **Stay awake with lid closed** | Keeps the Mac awake when you close it. If off, it stays awake only while open |
| **Also keep screen on** | Stops the screen from turning off too |
| **Launch at login** | Opens NoSleep when you log in, switched off |

> [!WARNING]
> A closed Mac that is awake still makes heat. Don't leave it running in a bag or sleeve.

## Permission

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="assets/permission-dark.png">
  <img src="assets/permission-light.png" width="300" align="right" alt="The NoSleep panel asking for permission, with Not now and Allow buttons">
</picture>

macOS lets only an administrator change what happens when the lid closes. The first time, click **Allow…** and enter your password in the macOS prompt. NoSleep never sees the password. **Not now** turns off **Stay awake with lid closed**, so you can use the rest of the app without it.

This adds one rule, `/etc/sudoers.d/nosleep`. It lets your user account run exactly two commands without a password: turn lid-closed sleep off, and turn it back on. Other programs running under your account can use those two commands as well.

To take the permission back, choose **… > Remove Permission…**.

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

NoSleep asks GitHub for the latest version when it opens and once a day after that. A dot on the **…** button means there is a new one; choose **… > Download Version** to get it. NoSleep never installs updates by itself.

The request carries nothing about you or your Mac beyond what any web request does. To stop it, open **… > About NoSleep** and turn off **Check automatically**. NoSleep makes no other connections.

## How it works

NoSleep asks macOS not to sleep when idle, the same way `caffeinate` does. For a closed lid it also turns on the `disablesleep` setting through `pmset`, then checks that macOS applied it.

That setting stays on until something turns it off, so a small helper process waits in the background and restores sleep if NoSleep crashes. If the helper is stopped too, or the Mac loses power, NoSleep restores sleep the next time it opens.

Battery, heat and the timer are checked every 30 seconds. NoSleep also tells you if another program changes the same setting.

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
2. Choose **… > Remove Permission…**, then quit.
3. Delete NoSleep from your Applications folder.

If you deleted the app first, remove the rule by hand:

```sh
sudo pmset -a disablesleep 0
sudo rm -f /etc/sudoers.d/nosleep
```

## License

[MIT](LICENSE)
