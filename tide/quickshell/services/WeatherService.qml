pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.config

// Weather from Open-Meteo (free, no account or key). Only the city name you typed is sent.
// Fetched only while the dashboard is open, at most every 30 minutes; cached in
// ~/.cache/tide-shell/weather.json so reopening is instant.
Singleton {
    id: root
    readonly property string city: Settings.dashboard.weatherCity.trim()
    readonly property bool fahrenheit: Settings.dashboard.weatherUnits === "f"
    readonly property string unit: fahrenheit ? "°F" : "°C"

    property var data: null          // { place, fetched, current: {...}, days: [...] }
    property bool loading: false
    property string error: ""

    function wanted() {
        if (!city) { data = null; error = ""; return; }
        const fresh = data && data.key === key() && Date.now() - data.fetched < 30 * 60 * 1000;
        if (!fresh && !fetcher.running) fetch();
    }
    function key() { return city.toLowerCase() + "|" + (fahrenheit ? "f" : "c"); }
    function fetch() {
        loading = true; error = "";
        fetcher.command = ["sh", "-c", `
            set -e
            geo=$(curl -fsS --max-time 10 -G https://geocoding-api.open-meteo.com/v1/search \\
                --data-urlencode "name=$1" -d count=1 -d format=json)
            lat=$(printf '%s' "$geo" | sed -n 's/.*"latitude":\\([-0-9.]*\\).*/\\1/p')
            lon=$(printf '%s' "$geo" | sed -n 's/.*"longitude":\\([-0-9.]*\\).*/\\1/p')
            [ -n "$lat" ] || { echo NOTFOUND; exit 0; }
            printf '%s\\n' "$geo"
            curl -fsS --max-time 10 -G https://api.open-meteo.com/v1/forecast \\
                -d latitude="$lat" -d longitude="$lon" -d timezone=auto -d forecast_days=4 \\
                -d current=temperature_2m,apparent_temperature,weather_code,wind_speed_10m,relative_humidity_2m,is_day \\
                -d daily=weather_code,temperature_2m_max,temperature_2m_min \\
                -d temperature_unit="$2"`, "sh", city, fahrenheit ? "fahrenheit" : "celsius"];
        fetcher.running = true;
    }
    Process {
        id: fetcher
        stdout: StdioCollector {
            onStreamFinished: {
                root.loading = false;
                const t = text.trim();
                if (t === "NOTFOUND") { root.error = "Couldn't find \"" + root.city + "\""; return; }
                const nl = t.indexOf("\n");
                try {
                    const geo = JSON.parse(t.slice(0, nl)).results[0];
                    const w = JSON.parse(t.slice(nl + 1));
                    const d = w.daily;
                    root.data = {
                        key: root.key(), fetched: Date.now(),
                        place: geo.name + (geo.country_code ? ", " + geo.country_code : ""),
                        current: {
                            temp: Math.round(w.current.temperature_2m), feels: Math.round(w.current.apparent_temperature),
                            code: w.current.weather_code, wind: Math.round(w.current.wind_speed_10m),
                            humidity: w.current.relative_humidity_2m, day: w.current.is_day === 1
                        },
                        days: d.time.map((date, i) => ({ date: date, code: d.weather_code[i],
                            hi: Math.round(d.temperature_2m_max[i]), lo: Math.round(d.temperature_2m_min[i]) }))
                    };
                    cache.setText(JSON.stringify(root.data));
                } catch (e) { root.error = "Weather unavailable (no internet?)"; }
            }
        }
        onExited: code => { if (code !== 0) { root.loading = false; root.error = "Weather unavailable (no internet?)"; } }
    }
    FileView {
        id: cache
        path: Paths.cache + "/weather.json"
        printErrors: false
        onLoaded: { try { const d = JSON.parse(text()); if (d && d.key === root.key()) root.data = d; } catch (e) {} }
    }
    onCityChanged: { data = null; error = ""; }

    // WMO weather codes -> Material Symbols icon + words
    function icon(code, day) {
        if (code === 0) return day === false ? "clear_night" : "clear_day";
        if (code <= 2) return day === false ? "partly_cloudy_night" : "partly_cloudy_day";
        if (code === 3) return "cloud";
        if (code <= 48) return "foggy";
        if (code <= 57) return "rainy_light";
        if (code <= 67) return "rainy";
        if (code <= 77) return "weather_snowy";
        if (code <= 82) return "rainy_heavy";
        if (code <= 86) return "weather_snowy";
        return "thunderstorm";
    }
    function words(code) {
        const m = { 0: "Clear", 1: "Mostly clear", 2: "Partly cloudy", 3: "Cloudy", 45: "Fog", 48: "Fog",
            51: "Light drizzle", 53: "Drizzle", 55: "Heavy drizzle", 56: "Freezing drizzle", 57: "Freezing drizzle",
            61: "Light rain", 63: "Rain", 65: "Heavy rain", 66: "Freezing rain", 67: "Freezing rain",
            71: "Light snow", 73: "Snow", 75: "Heavy snow", 77: "Snow grains", 80: "Showers", 81: "Showers",
            82: "Heavy showers", 85: "Snow showers", 86: "Snow showers", 95: "Thunderstorm", 96: "Thunderstorm", 99: "Thunderstorm" };
        return m[code] || "—";
    }
}
