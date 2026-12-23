<img src="Support/AppIcon.svg" width="112" alt="">

# NoSleep

NoSleep stops your Mac from going to sleep. It's a small menubar app: pick how long, click once, and your Mac stays awake, even on battery with the lid closed.

Use it when a download, build, backup or remote session has to finish while you're away.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="assets/panel-dark.png">
  <img src="assets/panel-light.png" width="640" alt="The NoSleep panel switched off, and awake for four hours with its settings open">
</picture>

## Features

- **Works with the lid closed.** No charger, external display or password needed.
- **Timer.** From 15 minutes to 8 hours, or until you turn it off. The panel shows when it ends.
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
3. Turn on the switch at the top. The moon turns into a sun, and the line under the switch says whether you can close the lid. A sun with a warning sign means it works only with the lid open.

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
| **Notify when it stops** | Tells you when the timer, battery, heat or unplugging ended it |
| **Click icon to turn on or off** | One click switches it. Right-click the icon to open the panel |
| **Colored menubar icon** | Makes the sun orange |

> [!WARNING]
> A closed Mac that is awake still makes heat. Don't leave it running in a bag or sleeve.

## Updates

NoSleep asks GitHub for the latest version when it opens and once a day after that. A dot next to **About NoSleep** means there is a new one; open it and click **Download**. NoSleep never installs updates by itself.

The request carries nothing about you or your Mac beyond what any web request does. To stop it, open **About NoSleep** and turn off **Check automatically**. NoSleep makes no other connections.

## How it works

NoSleep asks macOS not to sleep when idle, the same way `caffeinate` does. For a closed lid it also turns off lid sleep in the macOS kernel. That needs no password and changes no system files.

macOS sometimes turns lid sleep back on, so NoSleep turns it off again every second. A small helper process waits in the background and restores lid sleep if NoSleep crashes. While the charger and an external display are connected, macOS itself turns lid sleep off, so NoSleep leaves it that way. If you turn NoSleep off or quit it then, the helper restores lid sleep after you disconnect.

Battery level, heat and the timer are checked every 30 seconds.

**Known limits**

- Connecting or disconnecting the charger or a display while the lid is closed can still put the Mac to sleep. Open the lid first.
- Apple doesn't document this lid setting, so a macOS update could change it.
- Other apps that keep a closed Mac awake, such as Amphetamine, use the same setting. Use one at a time.
- If NoSleep freezes without quitting, the helper can't tell, and the Mac stays awake until you force quit it.

## If your Mac won't sleep

Open NoSleep and turn it off. If the app is gone, restart the Mac, which resets the lid setting.

If the panel says **Sleep is disabled outside NoSleep**, another tool left the `disablesleep` setting on. To turn it off, run:

```sh
sudo pmset -a disablesleep 0
```

To see what NoSleep, the lid and sleep did recently, run this in the source folder:

```sh
just logs 1h
```

## Uninstall

Quit NoSleep and delete it from your Applications folder.

## License

[MIT](LICENSE)
