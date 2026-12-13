.pragma library

function reference(value) {
    const match = /^https:\/\/github\.com\/([a-z0-9][a-z0-9-]{0,38})\/([a-z0-9_.-]{1,100})(?:\/milestone\/([1-9][0-9]{0,8}))?\/?(?:[?#][^\s]*)?$/
        .exec(String(value ?? "").trim().toLowerCase());
    if (!match)
        return "";
    const repo = match[2].replace(/\.git$/, "");
    if (!repo || repo === "." || repo === "..")
        return "";
    return "https://github.com/" + match[1] + "/" + repo + (match[3] ? "/milestone/" + match[3] : "");
}

function sources(projects) {
    return Array.from(new Set(projects.map(project => reference(project.github)).filter(Boolean)));
}
