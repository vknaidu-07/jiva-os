import QtQuick
import "Design.js" as Design

QtObject {
    id: state

    required property var configuration
    required property var catalog
    required property var projects

    property string category: "all"
    property string query: ""
    readonly property string terms: query.trim().toLocaleLowerCase()
    readonly property bool searching: terms.length > 0
    readonly property var defaultCategories: [
        { id: "work", label: "Work" },
        { id: "development", label: "Development" },
        { id: "media", label: "Media" },
        { id: "games", label: "Games" },
        { id: "system", label: "System" }
    ]
    readonly property var categories: readCategories()
    readonly property var assignments: Design.decode(configuration.launcherAssignments, ({}))
    readonly property var apps: catalog ? catalog.apps : []
    readonly property var displayedApps: category === "all" ? apps : apps.filter(app => groupsFor(app).includes(category))
    readonly property var searchRows: searching ? groupedResults() : []
    readonly property int resultCount: searchRows.filter(row => !row.heading).length

    function readCategories() {
        const saved = Design.decode(configuration.launcherCategories, defaultCategories);
        const categoryList = [{ id: "all", label: "All Apps" }];
        for (const item of saved) {
            if (!item || typeof item.id !== "string" || !/^[a-z0-9-]{1,60}$/.test(item.id) ||
                    typeof item.label !== "string" || !item.label.trim() || item.label.length > 24 ||
                    categoryList.some(existing => existing.id === item.id))
                continue;
            categoryList.push({ id: item.id, label: item.label });
            if (categoryList.length >= 16)
                break;
        }
        return categoryList;
    }

    function groupsFor(app) {
        if (Object.prototype.hasOwnProperty.call(assignments, app.id) && Array.isArray(assignments[app.id]))
            return assignments[app.id];
        return app.groups || [];
    }

    function setMembership(app, key, included) {
        if (!app || !app.id || key === "all" || !categories.some(item => item.id === key))
            return;
        const previous = groupsFor(app);
        if (previous.includes(key) === included)
            return;
        const next = Object.assign({}, assignments);
        next[app.id] = included ? previous.concat(key) : previous.filter(value => value !== key);
        configuration.launcherAssignments = JSON.stringify(next);
    }

    function saveCategory(id, label) {
        const normalized = label.trim();
        if (!normalized || normalized.length > 24)
            return "Enter a category name of up to 24 characters.";
        if (categories.some(item => item.id !== id &&
                item.label.toLocaleLowerCase() === normalized.toLocaleLowerCase()))
            return "This category name is already in use.";
        const next = categories.slice(1);
        if (!id) {
            if (categories.length >= 16)
                return "The launcher can hold up to 15 custom categories.";
            let candidate = "custom-" + Date.now().toString(36);
            while (next.some(item => item.id === candidate))
                candidate += "x";
            next.push({ id: candidate, label: normalized });
            category = candidate;
        } else {
            const index = next.findIndex(item => item.id === id);
            if (index < 0)
                return "Choose a category to rename.";
            next[index] = { id: id, label: normalized };
        }
        configuration.launcherCategories = JSON.stringify(next);
        return "";
    }

    function shiftCategory(direction) {
        const index = categories.findIndex(item => item.id === category);
        const next = Math.max(0, Math.min(categories.length - 1, index + direction));
        category = categories[next].id;
    }

    function groupedResults() {
        const tokens = terms.split(/\s+/);
        const nameMatches = text => tokens.every(token => text.toLocaleLowerCase().includes(token));
        const appMatches = apps.filter(app => nameMatches(app.label + " " + (app.subtitle || "")));
        const matches = projects.map((project, index) => ({
            projectIndex: index,
            label: project.name,
            subtitle: project.done + " of " + project.total + " milestones",
            icon: "folder",
            kind: "project"
        })).filter(project => nameMatches(project.label));

        const nativeResults = catalog && catalog.resultQuery === terms ? catalog : null;
        const sections = [
            { label: "Apps", results: appMatches },
            { label: "Files", results: nativeResults ? nativeResults.files : [] },
            { label: "Projects", results: matches },
            { label: "System settings", results: nativeResults ? nativeResults.settings : [] }
        ];
        const rows = [];
        for (const section of sections) {
            if (!section.results.length)
                continue;
            rows.push({ heading: true, label: section.label });
            rows.push(...section.results.slice(0, 30));
        }
        return rows;
    }
}
