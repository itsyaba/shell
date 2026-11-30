pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import Caelestia.I18n
import qs.components
import qs.components.controls
import qs.services
import qs.modules.nexus.common

// Sub-page for configuring and starting the Wi-Fi hotspot. Reached from the
// hotspot section on NetworkPage via nState.openSubPage.
PageBase {
    id: root

    property bool failed: false
    property bool showPassword: false
    property string errorMessage: ""

    function submit(): void {
        const ssid = ssidField.text.trim();
        if (ssid.length === 0) {
            ssidField.isError = true;
            ssidField.forceActiveFocus();
            return;
        }
        if (passwordField.text.length < 8 || passwordField.text.length > 63) {
            root.failed = false;
            passwordField.isError = true;
            passwordField.forceActiveFocus();
            return;
        }

        root.failed = false;

        const use5GHz = bandSelect.active === band5Item;
        Nmcli.startHotspot(ssid, passwordField.text, use5GHz ? "a" : "bg", result => {
            if (result && result.success) {
                root.nState.closeSubPage();
            } else {
                root.failed = true;
                passwordField.isError = true;
                // Many adapters can't host on 5 GHz (regulatory domain/driver), and nmcli's error doesn't say so
                if (use5GHz)
                    root.errorMessage = Tr.tr("Couldn't start a 5 GHz hotspot, your adapter may not support it. Try 2.4 GHz.");
                else
                    root.errorMessage = (result?.error ?? "").trim().split("\n").pop().replace(/^Error: /, "");
            }
        });
    }

    title: Tr.tr("Hotspot")
    isSubPage: true

    Component.onCompleted: {
        ssidField.text = Nmcli.hotspotSsid;
        passwordField.text = Nmcli.hotspotPassword;
    }

    ColumnLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        width: root.cappedWidth
        spacing: Tokens.spacing.large

        StyledText {
            Layout.fillWidth: true
            Layout.leftMargin: Tokens.padding.extraSmall
            text: Nmcli.canShareWifi || Nmcli.sharedHotspotActive ? Tr.tr("Other devices can connect to this hotspot and share your Wi-Fi connection. It uses the same channel as your Wi-Fi network.") : Tr.tr("Other devices can connect to this hotspot. Your Wi-Fi adapter is used for the hotspot, so you will be disconnected from your current Wi-Fi network while it is on.")
            color: Colours.palette.m3onSurfaceVariant
            font: Tokens.font.body.small
            wrapMode: Text.WordWrap
        }

        StyledTextField {
            id: ssidField

            Layout.fillWidth: true
            Layout.topMargin: Tokens.spacing.extraSmall
            // TRANSLATORS: SSID is a protocol term, leave it untranslated
            placeholderText: Tr.tr("Hotspot name (SSID)")
            leadingIcon: "wifi_tethering"
            errorText: Tr.tr("Hotspot name is required")
            inputMethodHints: Qt.ImhNoAutoUppercase | Qt.ImhNoPredictiveText

            onAccepted: passwordField.forceActiveFocus()
        }

        StyledTextField {
            id: passwordField

            Layout.fillWidth: true
            placeholderText: Tr.tr("Password")
            leadingIcon: "key"
            trailingIcon: root.showPassword ? "visibility_off" : "visibility"
            trailingIconClickable: true
            echoMode: root.showPassword ? TextInput.Normal : TextInput.Password
            // TRANSLATORS: WPA is a protocol name, leave it untranslated
            supportingText: Tr.tr("WPA passwords are 8 to 63 characters")
            errorText: root.failed ? (root.errorMessage || Tr.tr("Failed to start hotspot")) : Tr.tr("Password must be 8 to 63 characters")

            onAccepted: root.submit()
            onTrailingIconClicked: root.showPassword = !root.showPassword
        }

        SelectRow {
            id: bandSelect

            // In shared mode the band follows the Wi-Fi connection
            visible: !Nmcli.canShareWifi && !Nmcli.sharedHotspotActive
            first: true
            last: true
            label: Tr.tr("Band")
            subtext: Tr.tr("5 GHz is faster but not supported by every device")
            fallbackText: Tr.tr("2.4 GHz")
            fallbackIcon: "wifi"
            active: Nmcli.hotspotBand === "a" ? band5Item : band24Item

            menuItems: [
                MenuItem {
                    id: band24Item

                    icon: "wifi"
                    text: Tr.tr("2.4 GHz")
                },
                MenuItem {
                    id: band5Item

                    icon: "wifi"
                    text: Tr.tr("5 GHz")
                }
            ]
        }

        RowLayout {
            Layout.alignment: Qt.AlignRight
            Layout.topMargin: Tokens.spacing.extraSmall - parent.spacing
            spacing: Tokens.spacing.small

            TextButton {
                Layout.fillHeight: true
                isRound: true
                horizontalPadding: Tokens.padding.extraLarge
                type: TextButton.Tonal
                text: Tr.trCtx("Cancel", "button")
                onClicked: root.nState.closeSubPage()
            }

            // Start/apply button, swaps to a loading spinner while busy
            ButtonBase {
                id: startBtn

                shapeMorph: true
                isRound: true
                inactiveColour: Colours.palette.m3primary
                inactiveOnColour: Colours.palette.m3onPrimary
                stateLayer.disabled: Nmcli.hotspotBusy || ssidField.text.trim().length === 0

                implicitWidth: startMetrics.width + Tokens.padding.extraLarge * 2
                implicitHeight: startMetrics.height + Tokens.padding.medium * 2

                onClicked: {
                    if (!Nmcli.hotspotBusy && ssidField.text.trim().length > 0)
                        root.submit();
                }

                TextMetrics {
                    id: startMetrics

                    text: Nmcli.hotspotActive ? Tr.tr("Apply") : Tr.tr("Start hotspot")
                    font: startBtn.font
                }

                AnimLoader {
                    anchors.centerIn: parent
                    sourceComp: Nmcli.hotspotBusy ? startLoadingComp : startTextComp
                    outAnimType: Anim.SlowEffects
                    inAnimType: Anim.SlowEffects
                }

                Component {
                    id: startLoadingComp

                    LoadingIndicator {
                        implicitSize: Math.round(Tokens.font.body.medium.pointSize * 1.4)
                        color: startBtn.onColour
                    }
                }

                Component {
                    id: startTextComp

                    StyledText {
                        text: startMetrics.text
                        font: startBtn.font
                        color: startBtn.onColour
                    }
                }
            }
        }
    }
}
