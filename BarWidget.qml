import QtQuick
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "Model.js" as Model

// Net Speed Monitor
//
// Download on the left, upload on the right in the horizontal layout; upload
// above download in the vertical layout, as in Net Speed Monitor. Both sit in
// slots whose width is measured once from the widest string the current
// settings can produce, so a changing rate never moves the other reading or
// resizes the widget.
BarWidget {
  id: root
  moduleName: "io.github.benoiteirik.net-speed-monitor"

  Commons.Translations {
    id: strings
    directory: Qt.resolvedUrl("i18n")
  }

  // ---- Settings

  readonly property int refreshMs: Model.normalizeRefresh(setting("refreshMs", 1000))
  readonly property string unit: Model.normalizeUnit(setting("unit", "bits"))
  readonly property int decimals: Model.normalizeDecimals(setting("decimals", 1))
  readonly property string layoutMode: Model.normalizeLayout(setting("layout", "horizontal"))
  readonly property string markerMode: Model.normalizeMarker(setting("marker", "arrows"))
  readonly property bool bold: Model.normalizeBold(setting("bold", false))

  property bool settingsOpen: false

  function close() {
    root.settingsOpen = false
  }

  // Apply locally for an instant redraw, then persist the merged entry. The
  // shell writes shell.json and feeds the same values back to every bar
  // surface. Without a writable entry the choice stays for this session.
  function persist(values) {
    var entry = { id: root.moduleName }
    var current = root.settings || {}
    for (var existing in current) if (existing !== "id") entry[existing] = current[existing]
    for (var key in values) entry[key] = values[key]

    root.settings = entry
    if (root.bar && root.bar.shell && typeof root.bar.shell.updateEntryInline === "function")
      root.bar.shell.updateEntryInline(root.moduleName, entry)
  }

  // ---- Rates

  // Bytes per second; -1 means unknown and is shown as "--".
  property real rxRate: -1
  property real txRate: -1
  property var prevSample: null

  function localeNumber(value, digits) {
    return Commons.I18n.formatNumber(value, digits)
  }

  readonly property string rxText: {
    var language = Commons.I18n.language
    return Model.formatRate(root.rxRate, root.unit, root.decimals, root.localeNumber)
  }

  readonly property string txText: {
    var language = Commons.I18n.language
    return Model.formatRate(root.txRate, root.unit, root.decimals, root.localeNumber)
  }

  readonly property string collectorPath: {
    var url = String(Qt.resolvedUrl("bin/net-speed-sample"))
    if (url.indexOf("file://") === 0) url = url.slice(7)
    try {
      return decodeURIComponent(url)
    } catch (e) {
      return url
    }
  }

  function poll() {
    if (!sampler.running) sampler.running = true
  }

  function ingest(raw) {
    var sample = Model.parseSample(raw)
    var result = Model.computeRates(root.prevSample, sample)
    root.prevSample = result.sample
    root.rxRate = result.rxRate
    root.txRate = result.txRate
  }

  // A new interval restarts the baseline straight away: the first sample is
  // the reference and the next one, after the new interval, is the first rate.
  onRefreshMsChanged: {
    root.prevSample = null
    root.poll()
    pollTimer.restart()
  }

  Process {
    id: sampler
    command: ["sh", root.collectorPath]
    running: false
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.ingest(String(text || ""))
    }
    stderr: StdioCollector {
      waitForEnd: true
    }
    onExited: function(exitCode) {
      if (exitCode !== 0) root.ingest("")
    }
  }

  Timer {
    id: pollTimer
    interval: root.refreshMs
    repeat: true
    running: true
    triggeredOnStart: true
    onTriggered: root.poll()
  }

  // ---- Readout geometry

  // A real vertical bar is only one control wide, so it gets the speedometer
  // glyph and the settings card on click. On a horizontal bar the user picks
  // the two-line readout (horizontal) or the stacked one (vertical).
  readonly property bool compactBar: root.vertical
  readonly property bool stacked: !root.compactBar && root.layoutMode === "vertical"

  readonly property string fontFamily: bar && bar.fontFamily ? bar.fontFamily : Style.font.family
  readonly property color foreground: bar ? bar.barForeground : Commons.Color.foreground

  readonly property real rowPadding: root.stacked
    ? Math.max(0, Math.min(Style.space(2), (root.barSize - 14) / 2))
    : 0
  readonly property real rowHeight: root.stacked ? (root.barSize - root.rowPadding * 2) / 2 : root.barSize
  readonly property int readoutFontSize: root.stacked
    ? Math.max(7, Math.min(Style.font.caption, Math.floor(root.rowHeight - 1)))
    : Style.font.bodySmall

  // Worst-case string for the current unit family and decimals, measured in
  // the bar's own font, then the value slot holds that width for good.
  readonly property string valueProbeText: {
    var language = Commons.I18n.language
    return Model.widthProbe(root.unit, root.decimals, root.localeNumber)
  }

  readonly property string downMarker: root.markerMode === "letters" ? "D:" : "↓"
  readonly property string upMarker: root.markerMode === "letters" ? "U:" : "↑"

  TextMetrics {
    id: downArrowMetrics
    font.family: root.fontFamily
    font.pixelSize: root.readoutFontSize
    font.bold: root.bold
    text: root.downMarker
  }

  TextMetrics {
    id: upArrowMetrics
    font.family: root.fontFamily
    font.pixelSize: root.readoutFontSize
    font.bold: root.bold
    text: root.upMarker
  }

  // The probe follows the current weight, so bold digits get the wider slot
  // they need instead of spilling out of the one measured for regular text.
  TextMetrics {
    id: valueProbeMetrics
    font.family: root.fontFamily
    font.pixelSize: root.readoutFontSize
    font.bold: root.bold
    text: root.valueProbeText
  }

  readonly property real arrowWidth: Math.max(1, Math.ceil(Math.max(downArrowMetrics.advanceWidth, upArrowMetrics.advanceWidth)))
  readonly property real valueWidth: Math.ceil(valueProbeMetrics.advanceWidth) + 1
  readonly property real innerGap: Style.space(3)
  readonly property real betweenGap: Style.space(8)
  readonly property real groupWidth: root.arrowWidth + root.innerGap + root.valueWidth
  readonly property real readoutWidth: root.stacked
    ? root.groupWidth
    : root.groupWidth * 2 + root.betweenGap

  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  // ---- Bar button

  WidgetButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: root.compactBar ? "\u{F04C5}" : ""
    labelVisible: root.compactBar
    hasVisualContent: true
    horizontalMargin: 6
    fixedWidth: root.compactBar ? root.barSize : Math.ceil(root.readoutWidth + scaledHorizontalMargin * 2)
    fixedHeight: root.compactBar ? Style.bar.iconSlot : -1
    tooltipText: strings.t("tooltip")

    onPressed: function(mouseButton) {
      if (mouseButton === Qt.LeftButton) root.settingsOpen = !root.settingsOpen
    }

    Item {
      id: readout
      visible: !root.compactBar
      anchors.centerIn: parent
      width: root.readoutWidth
      height: root.barSize
      scale: button.pressScale

      // Download on the left, upload on the right.
      Item {
        id: sideBySide
        visible: !root.stacked
        anchors.fill: parent

        Repeater {
          model: [
            { glyph: root.downMarker, value: root.rxText, groupX: 0 },
            { glyph: root.upMarker, value: root.txText, groupX: root.groupWidth + root.betweenGap }
          ]

          delegate: Item {
            id: sideEntry
            required property var modelData
            x: modelData.groupX
            y: 0
            width: root.groupWidth
            height: sideBySide.height

            Text {
              width: root.arrowWidth
              height: parent.height
              text: sideEntry.modelData.glyph
              textFormat: Text.PlainText
              color: root.foreground
              font.family: root.fontFamily
              font.pixelSize: root.readoutFontSize
              font.bold: root.bold
              renderType: Text.NativeRendering
              horizontalAlignment: Text.AlignHCenter
              verticalAlignment: Text.AlignVCenter
            }

            Text {
              x: root.arrowWidth + root.innerGap
              width: root.valueWidth
              height: parent.height
              text: sideEntry.modelData.value
              textFormat: Text.PlainText
              color: root.foreground
              font.family: root.fontFamily
              font.pixelSize: root.readoutFontSize
              font.bold: root.bold
              font.features: ({ "tnum": 1 })
              renderType: Text.NativeRendering
              horizontalAlignment: Text.AlignRight
              verticalAlignment: Text.AlignVCenter
            }
          }
        }
      }

      // Upload on top, download below, as in Net Speed Monitor.
      Item {
        id: stackedRows
        visible: root.stacked
        anchors.fill: parent

        Repeater {
          model: [
            { glyph: root.upMarker, value: root.txText, rowY: root.rowPadding },
            { glyph: root.downMarker, value: root.rxText, rowY: root.rowPadding + root.rowHeight }
          ]

          delegate: Item {
            id: stackedEntry
            required property var modelData
            x: 0
            y: modelData.rowY
            width: root.groupWidth
            height: root.rowHeight

            Text {
              width: root.arrowWidth
              height: parent.height
              text: stackedEntry.modelData.glyph
              textFormat: Text.PlainText
              color: root.foreground
              font.family: root.fontFamily
              font.pixelSize: root.readoutFontSize
              font.bold: root.bold
              renderType: Text.NativeRendering
              horizontalAlignment: Text.AlignHCenter
              verticalAlignment: Text.AlignVCenter
            }

            Text {
              x: root.arrowWidth + root.innerGap
              width: root.valueWidth
              height: parent.height
              text: stackedEntry.modelData.value
              textFormat: Text.PlainText
              color: root.foreground
              font.family: root.fontFamily
              font.pixelSize: root.readoutFontSize
              font.bold: root.bold
              font.features: ({ "tnum": 1 })
              renderType: Text.NativeRendering
              horizontalAlignment: Text.AlignRight
              verticalAlignment: Text.AlignVCenter
            }
          }
        }
      }
    }
  }

  // ---- Settings card

  SettingsPopup {
    id: settingsPopup
    host: root
    layoutMode: root.layoutMode
    markerMode: root.markerMode
    refreshMs: root.refreshMs
    unit: root.unit
    decimals: root.decimals
    bold: root.bold

    onLayoutRequested: function(value) { root.persist({ layout: value }) }
    onMarkerRequested: function(value) { root.persist({ marker: value }) }
    onBoldRequested: function(value) { root.persist({ bold: value }) }
    onRefreshRequested: function(value) { root.persist({ refreshMs: value }) }
    onUnitRequested: function(value) { root.persist({ unit: value }) }
    onDecimalsRequested: function(value) { root.persist({ decimals: value }) }
  }
}
