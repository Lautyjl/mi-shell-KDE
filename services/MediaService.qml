pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.Mpris

Singleton {
    id: root

    // Clave (dbusName) del reproductor elegido manualmente por el usuario.
    // Si está vacío o el reproductor se cierra, se elige automáticamente.
    property string selectedPlayerKey: ""

    // Posición actual en segundos (sincronizada mientras reproduce)
    property real position: 0

    // Lista normalizada de reproductores MPRIS disponibles
    readonly property var rawPlayers: Mpris.players.values || []

    readonly property var players: {
        const list = root.rawPlayers;
        const out = [];
        for (let i = 0; i < list.length; i++) {
            const p = list[i];
            if (!p)
                continue;
            const key = String(p.dbusName || p.uniqueId || i);
            const identity = String(p.identity || "").trim();
            const desktop = String(p.desktopEntry || "").trim();
            const label = identity.length > 0
                ? identity
                : (desktop.length > 0 ? desktop : "Reproductor");

            out.push({
                key: key,
                dbusName: String(p.dbusName || ""),
                identity: label,
                desktopEntry: desktop,
                isPlaying: Boolean(p.isPlaying),
                playbackState: p.playbackState,
                trackTitle: String(p.trackTitle || ""),
                trackArtist: String(p.trackArtist || ""),
                trackAlbum: String(p.trackAlbum || ""),
                artUrl: String(p.trackArtUrl || ""),
                player: p
            });
        }
        return out;
    }

    readonly property int playerCount: players.length

    // Reproductor MPRIS activo (manual si sigue disponible, o mejor candidato automático)
    readonly property var activePlayer: {
        const list = root.players;
        if (list.length === 0)
            return null;

        if (root.selectedPlayerKey.length > 0) {
            for (let i = 0; i < list.length; i++) {
                if (list[i].key === root.selectedPlayerKey)
                    return list[i].player;
            }
        }

        // Prioridad 1: reproductor que esté reproduciendo ahora
        for (let i = 0; i < list.length; i++) {
            if (list[i].isPlaying || list[i].playbackState === MprisPlaybackState.Playing)
                return list[i].player;
        }

        // Prioridad 2: reproductor pausado o con título cargado
        for (let i = 0; i < list.length; i++) {
            if (list[i].playbackState === MprisPlaybackState.Paused || list[i].trackTitle.length > 0)
                return list[i].player;
        }

        return list[0].player;
    }

    readonly property string activePlayerKey: root.activePlayer
        ? String(root.activePlayer.dbusName || root.activePlayer.uniqueId || "")
        : ""

    readonly property bool hasPlayer: root.activePlayer !== null

    // Metadatos principales
    readonly property string playerIdentity: {
        if (!root.activePlayer)
            return "";
        const id = String(root.activePlayer.identity || "").trim();
        if (id.length > 0)
            return id;
        const desktop = String(root.activePlayer.desktopEntry || "").trim();
        return desktop.length > 0 ? desktop : "Reproductor";
    }

    readonly property string title: root.activePlayer ? String(root.activePlayer.trackTitle || "") : ""
    readonly property string artist: root.activePlayer ? String(root.activePlayer.trackArtist || "") : ""
    readonly property string album: root.activePlayer ? String(root.activePlayer.trackAlbum || "") : ""
    readonly property string artUrl: root.activePlayer ? String(root.activePlayer.trackArtUrl || "") : ""

    readonly property int playbackState: root.activePlayer
        ? root.activePlayer.playbackState
        : MprisPlaybackState.Stopped
    readonly property bool isPlaying: root.activePlayer ? Boolean(root.activePlayer.isPlaying) : false
    readonly property bool isPaused: root.playbackState === MprisPlaybackState.Paused

    // Visible en UI cuando hay algo reproduciéndose, pausado o con pista cargada
    readonly property bool hasActiveMedia: root.hasPlayer && (
        root.isPlaying ||
        root.isPaused ||
        root.title.length > 0 ||
        root.artist.length > 0
    )

    readonly property string displayTitle: root.title.length > 0
        ? root.title
        : (root.hasPlayer ? root.playerIdentity : "")

    // Capacidades del reproductor
    readonly property bool canControl: root.activePlayer ? Boolean(root.activePlayer.canControl) : false
    readonly property bool canPlay: root.activePlayer ? Boolean(root.activePlayer.canPlay) : false
    readonly property bool canPause: root.activePlayer ? Boolean(root.activePlayer.canPause) : false
    readonly property bool canTogglePlaying: root.activePlayer
        ? Boolean(root.activePlayer.canTogglePlaying || root.activePlayer.canPlay || root.activePlayer.canPause)
        : false
    readonly property bool canGoPrevious: root.activePlayer ? Boolean(root.activePlayer.canGoPrevious) : false
    readonly property bool canGoNext: root.activePlayer ? Boolean(root.activePlayer.canGoNext) : false
    readonly property bool positionSupported: root.activePlayer ? Boolean(root.activePlayer.positionSupported) : false
    readonly property bool lengthSupported: root.activePlayer ? Boolean(root.activePlayer.lengthSupported) : false
    readonly property bool canSeek: root.activePlayer ? Boolean(root.activePlayer.canSeek) : false
    readonly property bool canRaise: root.activePlayer ? Boolean(root.activePlayer.canRaise) : false

    // Duración en segundos (0 si el reproductor no la expone)
    readonly property real duration: (
        root.activePlayer &&
        root.lengthSupported &&
        root.activePlayer.length > 0
    ) ? root.activePlayer.length : 0

    readonly property real progress: root.duration > 0
        ? Math.max(0, Math.min(1, root.position / root.duration))
        : 0

    readonly property string positionText: root.formatTime(root.position)
    readonly property string durationText: root.formatTime(root.duration)

    onActivePlayerChanged: {
        // Limpiar selección manual si el reproductor dejó de existir
        if (root.selectedPlayerKey.length > 0) {
            let found = false;
            for (let i = 0; i < root.players.length; i++) {
                if (root.players[i].key === root.selectedPlayerKey) {
                    found = true;
                    break;
                }
            }
            if (!found)
                root.selectedPlayerKey = "";
        }
        root.syncPosition();
    }

    Connections {
        target: root.activePlayer
        ignoreUnknownSignals: true

        function onPositionChanged() {
            root.syncPosition();
        }
        function onPostTrackChanged() {
            root.syncPosition();
        }
        function onTrackTitleChanged() {
            root.syncPosition();
        }
        function onPlaybackStateChanged() {
            root.syncPosition();
        }
        function onLengthChanged() {
            root.syncPosition();
        }
    }

    // Actualiza la barra de progreso una vez por segundo mientras reproduce
    Timer {
        id: positionTimer
        interval: 1000
        repeat: true
        running: root.hasPlayer && root.isPlaying && root.positionSupported
        onTriggered: root.syncPosition()
    }

    function syncPosition() {
        if (!root.activePlayer || !root.positionSupported) {
            root.position = 0;
            return;
        }
        const raw = Number(root.activePlayer.position);
        if (!Number.isFinite(raw) || raw < 0) {
            root.position = 0;
            return;
        }
        root.position = root.duration > 0 ? Math.min(root.duration, raw) : raw;
    }

    function selectPlayer(key) {
        root.selectedPlayerKey = String(key || "");
        root.syncPosition();
    }

    function playPause() {
        const p = root.activePlayer;
        if (!p)
            return;
        if (p.canTogglePlaying) {
            p.togglePlaying();
        } else if (p.isPlaying && p.canPause) {
            p.pause();
        } else if (!p.isPlaying && p.canPlay) {
            p.play();
        }
    }

    function previous() {
        const p = root.activePlayer;
        if (!p || !p.canGoPrevious)
            return;
        p.previous();
    }

    function next() {
        const p = root.activePlayer;
        if (!p || !p.canGoNext)
            return;
        p.next();
    }

    function seekTo(targetSeconds) {
        const p = root.activePlayer;
        if (!p || !p.canSeek)
            return;
        const clamped = root.duration > 0
            ? Math.max(0, Math.min(root.duration, Number(targetSeconds)))
            : Math.max(0, Number(targetSeconds));
        if (!Number.isFinite(clamped))
            return;
        if (p.positionSupported) {
            p.position = clamped;
        } else {
            p.seek(clamped - root.position);
        }
        root.position = clamped;
    }

    function seekBy(offsetSeconds) {
        const p = root.activePlayer;
        if (!p || !p.canSeek)
            return;
        const delta = Number(offsetSeconds);
        if (!Number.isFinite(delta))
            return;
        p.seek(delta);
        Qt.callLater(root.syncPosition);
    }

    function raisePlayer() {
        const p = root.activePlayer;
        if (!p || !p.canRaise)
            return;
        p.raise();
    }

    function formatTime(seconds) {
        const total = Math.max(0, Math.floor(Number(seconds) || 0));
        const hrs = Math.floor(total / 3600);
        const mins = Math.floor((total % 3600) / 60);
        const secs = total % 60;
        const secStr = String(secs).padStart(2, "0");
        if (hrs > 0)
            return hrs + ":" + String(mins).padStart(2, "0") + ":" + secStr;
        return mins + ":" + secStr;
    }
}
