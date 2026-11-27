import QtQuick
import Quickshell.Services.Mpris
import Quickshell.Wayland

// Keeps the session awake while media plays, so a video doesn't hand the
// desktop to the screensaver and lock. Browsers ask for this over the
// org.freedesktop.ScreenSaver D-Bus API, which nothing here answers (the
// shell's idle service only honours Wayland inhibitors), so watch MPRIS
// instead and hold a Wayland inhibitor on the bar surface.
//
// Dedicated music apps are left out: an album playing with nobody at the
// desk should still let the machine lock. Note this can't tell a browser
// video from browser audio — a music tab in Zen will also keep it awake.
IdleInhibitor {
  id: root

  readonly property var musicApps: ["spotify", "youtubemusic", "youtube-music", "com.github.th_ch.youtube_music", "rhythmbox", "elisa", "amberol", "tidal-hifi", "cider"]

  function isMusicApp(player) {
    var entry = String(player.desktopEntry || "").toLowerCase()
    var name = String(player.identity || "").toLowerCase()
    for (var i = 0; i < musicApps.length; i++) {
      if (entry === musicApps[i] || name === musicApps[i]) return true
    }
    return false
  }

  readonly property bool videoPlaying: {
    var values = Mpris.players.values
    for (var i = 0; i < values.length; i++) {
      var p = values[i]
      // playerctld only mirrors another player; judge the real one.
      if (String(p.dbusName || "").indexOf("playerctld") !== -1) continue
      if (p.playbackState === MprisPlaybackState.Playing && !isMusicApp(p)) return true
    }
    return false
  }

  enabled: videoPlaying
}
