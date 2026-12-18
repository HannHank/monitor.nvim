# 🖥️monitor.nvim🖥️
Never want to leave your lovely Neovim surrounding? Then *monitor.nvim* is the perfect plugin for you <img src="./images/8276_Cool_Finger_Guns.png" alt="drawing" width="30"/>   
Manage your Monitor-Setup through Neovim without leaving it ..Today!
## Installation
It should be installable through all common nvim plugin-manager
In addition you need to install: [plenary.nvim](https://github.com/nvim-lua/plenary.nvim)

For example with **Lazy.nvim**:
```
    {
        "HannHank/monitor.nvim",
        dependencies = {"nvim-lua/plenary.nvim"}
    }

```

## Usage
For now after installation the command :*Monitor* will be (hopefully) available in neovim. 
The UI is basically just a floating buffer that gets filled with the current configuration of your setup.

For example (old version):

![example_1](./images/example_1.png)

- With *\[\*\]* you can define your display groups and group your monitors like a charm → Same group = **Same output**
- *[-1]* stands for **not configured** and you can also use this to *disable* a connected monitor
- By *moving* the lines, you can adapt the left and right placement of the monitors around the **primary** one. 
    - Above = **placement to the left**
    - Below = **placement to the right** 
So for instance, in my setup **DisplayPort-0** is below my **Primary** Monitor and therefore to the right of **eDP**
### Resolution and refresh rate
Each line contains a resolution token in curly braces, followed by the available resolutions of that monitor:
```
[0] eDP connected (primary) {auto} -- 1:1920x1080 2:1680x1050 3:1280x1024 4:1440x900 5:1280x800 ...
[1] DisplayPort-0 connected {auto} -- 1:2560x1440(144/120/60) 2:1920x1080(144/60) 3:1280x720 ...
```
Edit the token to pick a resolution before activating:
- *{auto}* → let xrandr pick the preferred resolution (default, `--auto`)
- *{2}* → use the 2nd resolution from the list
- *{1280x720}* → set this resolution directly (`--mode 1280x720`)

Add *@rate* to any of these to also pick a refresh rate (`--rate`):
- *{1@144}* → the 1st resolution from the list at 144 Hz
- *{1920x1080@60}* → 1920x1080 at 60 Hz
- *{auto@144}* → the monitor's preferred resolution at 144 Hz

**Mirroring to a projector**: monitors in the same group show the same picture, but each one still uses its own resolution. 
If they differ, the smaller screen only shows the top-left part of the bigger one. 
To fix this, set both to a resolution that appears in both lists: 

```bash
[0] eDP-1 connected (primary) {1024x768} -- 1:1920x1080 2:1680x1050 ...
[0] HDMI-1 connected {1024x768} -- 1:1024x768 2:800x600 ... 
```

### Mapping
- *Enter* → closes the window and active the setting 
- *space + t* → runs the current setting, but keeps the buffer open


## Motivation
The plugin does not really solve any problem in general. I just wanted to learn how to write *Neovim* plugins and always used xrandr in the terminal.
For me it is faster and easier to use this plugin to manage my monitors despite that there is also a bunch of graphical implementation for that, like: [arandr](https://christian.amsuess.com/tools/arandr/)
