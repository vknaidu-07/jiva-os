import QtQuick
import "Design.js" as Design

Item {
    id: weather
    visible: false
    required property var configuration
    property bool overviewVisible: false
    readonly property var location: Design.decode(configuration.weatherLocation, ({}))
    readonly property bool configured: Number.isFinite(location.latitude) && Math.abs(location.latitude) <= 90
        && Number.isFinite(location.longitude) && Math.abs(location.longitude) <= 180
        && typeof location.label === "string"
    property var results: []
    property var forecast: null
    property string searchError: ""
    property string forecastError: ""
    property date lastUpdated
    property var searchRequest
    property var forecastRequest
    readonly property bool searching: Boolean(searchRequest)
    readonly property bool loading: Boolean(forecastRequest)

    function validCity(site) {
        return site && typeof site.name === "string" &&
            Number.isFinite(site.latitude) && Math.abs(site.latitude) <= 90 &&
            Number.isFinite(site.longitude) && Math.abs(site.longitude) <= 180;
    }

    function cityLabel(site) {
        return [site.name, site.admin1, site.country].filter(
            (value, index, labels) => typeof value === "string" && value && labels.indexOf(value) === index
        ).join(", ");
    }

    function search(query) {
        query = query.trim();
        if (query.length < 2 || searching)
            return;
        results = [];
        searchError = "";
        const request = new XMLHttpRequest();
        searchRequest = request;
        request.onreadystatechange = () => {
            if (request.readyState !== XMLHttpRequest.DONE || searchRequest !== request)
                return;
            searchRequest = null;
            searchTimeout.stop();
            if (request.status !== 200) {
                searchError = "City search is unavailable. Try again.";
                return;
            }
            const data = Design.decode(request.responseText, ({}));
            if (Array.isArray(data.results))
                results = data.results.filter(validCity);
            if (!results.length)
                searchError = "No matching cities.";
        };
        request.open("GET", "https://geocoding-api.open-meteo.com/v1/search?count=5&name=" + encodeURIComponent(query));
        request.send();
        searchTimeout.restart();
    }

    function choose(site) {
        if (!validCity(site))
            return;
        configuration.weatherLocation = JSON.stringify({
            latitude: Math.round(site.latitude * 100) / 100,
            longitude: Math.round(site.longitude * 100) / 100,
            label: cityLabel(site)
        });
        results = [];
    }

    function updateForecast(force) {
        if (!configured || loading)
            return;
        if (!force && forecast && Date.now() - lastUpdated.getTime() < 30 * 60 * 1000)
            return;
        forecastError = "";
        const request = new XMLHttpRequest();
        forecastRequest = request;
        request.onreadystatechange = () => {
            if (request.readyState !== XMLHttpRequest.DONE || forecastRequest !== request)
                return;
            forecastRequest = null;
            forecastTimeout.stop();
            const data = Design.decode(request.responseText, ({}));
            if (request.status !== 200 || !data.current ||
                    !Number.isFinite(data.current.temperature_2m) || !Number.isFinite(data.current.weather_code)) {
                forecastError = "Forecast unavailable";
                return;
            }
            forecast = data.current;
            lastUpdated = new Date();
        };
        const position = "latitude=" + location.latitude + "&longitude=" + location.longitude;
        request.open("GET", "https://api.open-meteo.com/v1/forecast?" + position + "&current=temperature_2m,weather_code");
        request.send();
        forecastTimeout.restart();
    }

    function summary() {
        if (!forecast)
            return loading ? "Updating forecast…" : (forecastError || "Choose a forecast location");
        const code = forecast.weather_code;
        let condition = "Cloudy";
        if (code === 0)
            condition = "Clear";
        else if (code === 1 || code === 2)
            condition = "Partly cloudy";
        else if (code === 45 || code === 48)
            condition = "Fog";
        else if (code >= 95)
            condition = "Thunderstorms";
        else if (code >= 71 && code <= 77 || code === 85 || code === 86)
            condition = "Snow";
        else if (code >= 51)
            condition = "Rain";
        return Math.round(forecast.temperature_2m) + "°C  ·  " + condition;
    }

    function cancel(request) {
        if (request) {
            request.onreadystatechange = null;
            request.abort();
        }
    }

    onLocationChanged: {
        cancel(forecastRequest);
        forecastRequest = null;
        forecastTimeout.stop();
        forecast = null;
        forecastError = "";
        if (overviewVisible)
            Qt.callLater(updateForecast, true);
    }
    onOverviewVisibleChanged: if (overviewVisible) updateForecast(false)
    Component.onDestruction: {
        cancel(searchRequest);
        cancel(forecastRequest);
    }

    Timer {
        id: searchTimeout
        interval: 12000
        onTriggered: {
            weather.cancel(weather.searchRequest);
            weather.searchRequest = null;
            weather.searchError = "City search timed out. Try again.";
        }
    }
    Timer {
        id: forecastTimeout
        interval: 12000
        onTriggered: {
            weather.cancel(weather.forecastRequest);
            weather.forecastRequest = null;
            weather.forecastError = "Forecast unavailable";
        }
    }
    Timer {
        interval: 30 * 60 * 1000
        running: weather.configured && weather.overviewVisible
        repeat: true
        onTriggered: weather.updateForecast(true)
    }
}
