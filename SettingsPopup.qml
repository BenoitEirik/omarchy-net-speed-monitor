import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// The settings card that drops under the bar widget. It is presentational:
// every choice is sent to BarWidget, which applies it and writes it back to
// the widget's shell.json entry.
PopupCard {
  id: root

  property var host: null
  property string layoutMode: "horizontal"
  property string markerMode: "arrows"
  property int refreshMs: 1000
  property string unit: "bits"
  property int decimals: 1
  property bool bold: false

  signal layoutRequested(string value)
  signal markerRequested(string value)
  signal boldRequested(bool value)
  signal refreshRequested(int value)
  signal unitRequested(string value)
  signal decimalsRequested(int value)

  readonly property color textColor: Commons.Color.popups.text
  readonly property color mutedColor: Commons.Util.alpha(textColor, 0.62)

  function intervalLabel(ms) {
    var value = Number(ms) / 1000
    var digits = Number(ms) % 1000 === 0 ? 0 : 1
    return Commons.I18n.formatNumber(value, digits) + " s"
  }

  anchorItem: host
  bar: host ? host.bar : null
  owner: host
  open: host ? host.settingsOpen === true : false

  contentWidth: fittedContentWidth(Style.space(304))
  contentHeight: fittedContentHeight(column.implicitHeight)

  Column {
    id: column
    width: parent.width
    spacing: Style.space(10)

    // PopupCard sends every direct child to its content list, which only
    // takes Items, so the non-visual catalog lives inside the Column.
    Commons.Translations {
      id: strings
      directory: Qt.resolvedUrl("i18n")
    }

    Text {
      textFormat: Text.PlainText
      text: strings.t("title")
      color: root.textColor
      font.family: Style.font.family
      font.pixelSize: Style.font.subtitle
      font.bold: true
      width: parent.width
      elide: Text.ElideRight
    }

    Column {
      width: parent.width
      spacing: Style.space(4)

      Text {
        textFormat: Text.PlainText
        text: strings.t("settings.layout")
        color: root.mutedColor
        font.family: Style.font.family
        font.pixelSize: Style.font.caption
        font.bold: true
      }

      ButtonGroup {
        options: [
          { value: "horizontal", label: strings.t("layout.horizontal") },
          { value: "vertical", label: strings.t("layout.vertical") }
        ]
        value: root.layoutMode
        foreground: root.textColor
        background: "transparent"
        accent: Commons.Color.accent
        onChanged: function(value) { root.layoutRequested(String(value)) }
      }
    }

    Column {
      width: parent.width
      spacing: Style.space(4)

      Text {
        textFormat: Text.PlainText
        text: strings.t("settings.markers")
        color: root.mutedColor
        font.family: Style.font.family
        font.pixelSize: Style.font.caption
        font.bold: true
      }

      ButtonGroup {
        options: [
          { value: "arrows", label: strings.t("markers.arrows") },
          { value: "letters", label: strings.t("markers.letters") }
        ]
        value: root.markerMode
        foreground: root.textColor
        background: "transparent"
        accent: Commons.Color.accent
        onChanged: function(value) { root.markerRequested(String(value)) }
      }
    }

    Column {
      width: parent.width
      spacing: Style.space(4)

      Text {
        textFormat: Text.PlainText
        text: strings.t("settings.weight")
        color: root.mutedColor
        font.family: Style.font.family
        font.pixelSize: Style.font.caption
        font.bold: true
      }

      ButtonGroup {
        options: [
          { value: "false", label: strings.t("weight.regular") },
          { value: "true", label: strings.t("weight.bold") }
        ]
        value: root.bold ? "true" : "false"
        foreground: root.textColor
        background: "transparent"
        accent: Commons.Color.accent
        onChanged: function(value) { root.boldRequested(String(value) === "true") }
      }
    }

    Column {
      width: parent.width
      spacing: Style.space(4)

      Text {
        textFormat: Text.PlainText
        text: strings.t("settings.refresh")
        color: root.mutedColor
        font.family: Style.font.family
        font.pixelSize: Style.font.caption
        font.bold: true
      }

      ButtonGroup {
        options: [500, 1000, 2000, 5000].map(function(ms) {
          return { value: String(ms), label: root.intervalLabel(ms) }
        })
        value: String(root.refreshMs)
        foreground: root.textColor
        background: "transparent"
        accent: Commons.Color.accent
        onChanged: function(value) { root.refreshRequested(Number(value)) }
      }
    }

    Column {
      width: parent.width
      spacing: Style.space(4)

      Text {
        textFormat: Text.PlainText
        text: strings.t("settings.unit")
        color: root.mutedColor
        font.family: Style.font.family
        font.pixelSize: Style.font.caption
        font.bold: true
      }

      ButtonGroup {
        options: [
          { value: "bits", label: strings.t("unit.bits") },
          { value: "bytes", label: strings.t("unit.bytes") }
        ]
        value: root.unit
        foreground: root.textColor
        background: "transparent"
        accent: Commons.Color.accent
        onChanged: function(value) { root.unitRequested(String(value)) }
      }
    }

    Column {
      width: parent.width
      spacing: Style.space(4)

      Text {
        textFormat: Text.PlainText
        text: strings.t("settings.decimals")
        color: root.mutedColor
        font.family: Style.font.family
        font.pixelSize: Style.font.caption
        font.bold: true
      }

      ButtonGroup {
        options: [
          { value: "0", label: Commons.I18n.formatNumber(0, 0) },
          { value: "1", label: Commons.I18n.formatNumber(1, 0) },
          { value: "2", label: Commons.I18n.formatNumber(2, 0) },
          { value: "3", label: Commons.I18n.formatNumber(3, 0) }
        ]
        value: String(root.decimals)
        foreground: root.textColor
        background: "transparent"
        accent: Commons.Color.accent
        onChanged: function(value) { root.decimalsRequested(Number(value)) }
      }
    }
  }
}
