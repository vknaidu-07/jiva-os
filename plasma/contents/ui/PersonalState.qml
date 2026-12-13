import QtQuick
import "Design.js" as Design
import "GitHubProjects.js" as GitHub

QtObject {
    id: store
    required property var configuration

    readonly property var tasks: Design.decode(configuration.taskData, [])
        .filter(task => task && typeof task.text === "string" && typeof task.done === "boolean")
    readonly property var projects: Design.decode(configuration.projectData, [])
        .filter(project => project && typeof project.name === "string" &&
            Number.isInteger(project.done) && Number.isInteger(project.total) &&
            project.done >= 0 && project.total > 0 && project.done <= project.total)
    readonly property int completed: tasks.filter(task => task.done).length

    function addTask(text) {
        const cleaned = text.trim();
        if (!cleaned || tasks.length >= 50)
            return false;
        configuration.taskData = JSON.stringify(tasks.concat([{ text: cleaned, done: false }]));
        return true;
    }

    function toggleTask(index) {
        if (!tasks[index])
            return;
        const next = tasks.slice();
        next[index] = { text: tasks[index].text, done: !tasks[index].done };
        configuration.taskData = JSON.stringify(next);
    }

    function removeTask(index) {
        if (!tasks[index])
            return;
        configuration.taskData = JSON.stringify(tasks.filter((_, position) => position !== index));
    }

    function saveProject(index, name, done, total, github) {
        name = name.trim();
        const address = GitHub.reference(github);
        if (String(github ?? "").trim() && !address)
            return false;
        if (!name || !/^\d+$/.test(done) || !/^\d+$/.test(total))
            return false;
        done = Number(done);
        total = Number(total);
        if (total < 1 || total > 9999 || done > total)
            return false;
        const nextProject = { name: name, done: done, total: total };
        if (address)
            nextProject.github = address;
        const next = projects.slice();
        if (index < 0) {
            if (projects.length >= 20)
                return false;
            next.push(nextProject);
        } else {
            if (!next[index])
                return false;
            next[index] = nextProject;
        }
        configuration.projectData = JSON.stringify(next);
        return true;
    }

    function removeProject(index) {
        if (projects[index])
            configuration.projectData = JSON.stringify(projects.filter((_, position) => position !== index));
    }
}
