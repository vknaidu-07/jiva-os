(function () {
    const desktop = desktopsForActivity(currentActivity()).find(item => item.screen === 0);
    if (!desktop || desktop.type !== "local.jiva.desktop") {
        print("Select Jiva Desktop on the primary screen before adding its dock.");
        return;
    }

    const dockPlugin = "local.jiva.dock";
    const launchers = ["applications:org.kde.dolphin.desktop", "applications:org.kde.konsole.desktop"];
    const existing = panels().find(panel => panel.widgets(dockPlugin).length > 0);
    if (existing) {
        const widgets = existing.widgets();
        const launcher = widgets.find(widget => widget.type === dockPlugin);
        const tasks = widgets.filter(widget => widget.type === "org.kde.plasma.icontasks");
        const pagers = widgets.filter(widget => widget.type === "org.kde.plasma.pager");
        const standardLayout = existing.location === "bottom" &&
            widgets.length === 3 && tasks.length === 1 && pagers.length === 1;

        launcher.currentConfigGroup = ["General"];
        if (standardLayout) {
            tasks[0].currentConfigGroup = ["General"];
            launcher.writeConfig("launchers", tasks[0].readConfig("launchers", launchers));
            launcher.writeConfig("showTaskbar", true);
            launcher.reloadConfig();
            tasks[0].remove();
            pagers[0].remove();
            print("Jiva taskbar updated and existing pinned apps imported.");
        } else if (widgets.length > 1 || existing.location !== "bottom") {
            launcher.writeConfig("showTaskbar", false);
            launcher.reloadConfig();
            print("Custom panel layout retained with the Jiva launcher.");
        } else {
            print("The Jiva taskbar is already present.");
        }
        return;
    }

    const dock = new Panel;
    dock.location = "bottom";
    dock.height = 62;
    dock.floating = true;
    dock.lengthMode = "fit";
    dock.alignment = "center";
    dock.hiding = "autohide";

    const launcher = dock.addWidget(dockPlugin);
    launcher.globalShortcut = "Meta+Space";
    print("Jiva taskbar added. Enable edge reveal and move near the bottom, or press Meta+Space for Apps.");
})();
