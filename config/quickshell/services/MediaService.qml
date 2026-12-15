pragma Singleton
import Quickshell
import Quickshell.Services.Mpris

// One authoritative MPRIS player for every surface (bar, lock, media OSD, lyrics).
//
// Before this service each module had its own rule: the bar used the first playing
// Mpris player, the OSD used playerctl's first playing player plus a follow stream
// that applied whichever player updated last, and lyrics used the first playing or
// paused player. With more than one player those three rules pick different tracks.
//
// The policy here is deliberately deterministic:
//   1. playing players before paused/stopped ones,
//   2. music players before browsers, in the order below,
//   3. a stable name tie-break.
// A paused Spotify therefore loses to a playing Firefox, but two playing players
// never flap between polls.
Singleton {
    id: root

    readonly property var musicPlayers: [
        "spotify", "spotifyd", "spotify_player", "spotify-launcher", "ncspot",
        "mpd", "mopidy", "cmus", "rhythmbox", "strawberry", "amberol", "lollypop",
        "deadbeef", "audacious", "quodlibet", "clementine", "elisa",
        "youtube-music", "tidal", "deezer", "qobuz", "plex", "jellyfin"
    ]
    readonly property var browserPlayers: [
        "firefox", "librewolf", "zen", "chromium", "chrome", "google-chrome",
        "brave", "vivaldi", "opera", "edge", "microsoft-edge",
        "plasma-browser-integration"
    ]
    readonly property var musicSites: [
        "music.youtube.com", "open.spotify.com", "soundcloud.com", "bandcamp.com",
        "music.apple.com", "tidal.com", "deezer.com", "music.amazon.", "pandora.com",
        "qobuz.com", "listen.tidal.com", "radio.", "last.fm"
    ]

    function shortName(p) {
        if (!p) return ""
        return String(p.dbusName ?? "")
            .replace("org.mpris.MediaPlayer2.", "")
            .split(".")[0].toLowerCase()
    }

    function isMusic(p) {
        if (!p) return false
        const name = shortName(p)
        if (musicPlayers.indexOf(name) >= 0) return true
        if (browserPlayers.indexOf(name) < 0) return false
        if ((p.trackAlbum ?? "") !== "") return true
        const u = String((p.metadata ?? {})["xesam:url"] ?? "").toLowerCase()
        return musicSites.some(s => u.indexOf(s) >= 0)
    }

    function rank(p) {
        if (!p) return 999999
        const idx = musicPlayers.indexOf(shortName(p))
        const pref = idx >= 0 ? idx : (browserPlayers.indexOf(shortName(p)) >= 0 ? 100 : 200)
        const state = p.isPlaying ? 0 : ((p.trackTitle ?? "") !== "" ? 1 : 2)
        return state * 1000 + pref
    }

    readonly property var all: Mpris.players.values

    function pick(musicOnly) {
        const pool = musicOnly === false ? all : all.filter(p => isMusic(p))
        if (pool.length === 0) return null
        return pool.slice().sort((a, b) => {
            const d = rank(a) - rank(b)
            return d !== 0 ? d : shortName(a).localeCompare(shortName(b))
        })[0] ?? null
    }

    // Music-only is the default for all media surfaces; callers that expose a
    // "music only" switch use pick(false) when it is off.
    readonly property var active: pick(true) ?? pick(false)
    readonly property string activeName: shortName(active)
    readonly property bool playing: active !== null && active.isPlaying === true

    // Properties used by the media OSD and lyrics card. They are plain bindings so
    // every consumer sees the same track and the same position anchor.
    readonly property string title: active ? (active.trackTitle ?? "") : ""
    readonly property string artist: active ? (active.trackArtist ?? "") : ""
    readonly property string album: active ? (active.trackAlbum ?? "") : ""
    readonly property string artUrl: active ? (active.trackArtUrl ?? "") : ""
    readonly property real length: active ? (active.length ?? 0) : 0
    readonly property real position: active ? (active.position ?? 0) : 0
    readonly property string status: active ? (active.isPlaying ? "Playing" : "Paused") : "Stopped"

    function playPause() {
        const p = active
        if (!p) return
        if (p.canTogglePlaying) p.togglePlaying()
        else if (p.isPlaying && p.canPause) p.pause()
        else if (p.canPlay) p.play()
    }

    function next() { if (active && active.canGoNext) active.next() }
    function previous() { if (active && active.canGoPrevious) active.previous() }
    function seek(ratio) {
        const p = active
        if (!p || !p.canSeek || p.length <= 0) return
        const target = Math.max(0, Math.min(1, ratio)) * p.length
        p.seek(target - p.position)
    }
}
