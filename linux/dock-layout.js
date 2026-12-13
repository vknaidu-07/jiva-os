(function () {
    const desktop = desktopsForActivity(currentActivity()).find(item => item.screen === 0);
    if (!desktop || desktop.type !== "local.jiva.desktop") {
        print("Select Jiva Desktop on the primary screen before adding its dock.");
        return;
    }

    const dockPlugin = "local.jiva.dock";
    const existing = panels().find(panel => panel.widgets(dockPlugin).length > 0);
    if (existing) {
        print("The Jiva dock is already present.");
        return;
    }

    const dock = new Panel;
    dock.location = "bottom";
    dock.height = 58;
    dock.floating = true;
    dock.lengthMode = "fit";
    dock.alignment = "center";
    dock.hiding = "autohide";

    const launcher = dock.addWidget(dockPlugin);
    launcher.globalShortcut = "Meta+Space";

    const tasks = dock.addWidget("org.kde.plasma.icontasks");
    tasks.currentConfigGroup = ["General"];
    tasks.writeConfig("launchers", ["applications:org.kde.dolphin.desktop", "applications:org.kde.konsole.desktop"]);
    tasks.reloadConfig();

    dock.addWidget("org.kde.plasma.pager");
    print("Jiva dock added. Move to the bottom edge or press Meta+Space.");
})();
