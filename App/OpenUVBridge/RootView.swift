// Copyright 2026 Josh Howard
// SPDX-License-Identifier: Apache-2.0

import SwiftUI
import UniformTypeIdentifiers
import UVBridgeCore

struct RootView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        VStack(spacing: 0) {
            FieldBanner(text: model.modeSummary)
                .accessibilityLabel("Link mode. \(model.modeSummary)")
            TabView {
                RadioView()
                    .tabItem { Label("Radio", systemImage: "antenna.radiowaves.left.and.right") }
                StationsView()
                    .tabItem { Label("Stations", systemImage: "mappin.and.ellipse") }
                LogView()
                    .tabItem { Label("Log", systemImage: "list.bullet.rectangle") }
                SettingsView()
                    .tabItem { Label("Settings", systemImage: "gearshape") }
            }
            .tint(FieldTheme.amber)
        }
        .background(FieldTheme.background)
        .frame(maxWidth: 720)
        .frame(maxWidth: .infinity)
    }
}

struct RadioView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text(model.modeName.uppercased())
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(FieldTheme.amber)
                Text(model.radioStatus)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(FieldTheme.text)
                Text("iTAK stays on \(model.localConnect). You import that once and leave it there, on the trail and on the network.")
                    .font(.subheadline)
                    .foregroundStyle(FieldTheme.dim)
                if let hint = model.radioHint {
                    Text(hint)
                        .font(.subheadline)
                        .foregroundStyle(FieldTheme.warn)
                        .padding(12)
                        .background(FieldTheme.panel)
                }
                if model.discovered.isEmpty {
                    FieldEmpty(
                        title: "No KISS TNC advertising",
                        detail: "On a UV-PRO, VR-N76, or GA-5WB open Menu, General Settings, and turn KISS TNC on. Quit the radio's own app. The Bluetooth link is exclusive."
                    )
                } else {
                    ForEach(model.discovered) { radio in
                        Button {
                            model.connectRadio(radio.id)
                        } label: {
                            HStack {
                                VStack(alignment: .leading) {
                                    Text(radio.name).foregroundStyle(FieldTheme.text)
                                    Text(radio.id.uuidString.prefix(8) + "…").font(.caption.monospaced()).foregroundStyle(FieldTheme.dim)
                                }
                                Spacer()
                                Text("\(radio.rssi) dBm").font(.caption.monospaced()).foregroundStyle(FieldTheme.amber)
                            }
                            .padding(12)
                            .background(FieldTheme.panel)
                        }
                        .buttonStyle(.plain)
                    }
                }
                if model.radioPanel.control {
                    Text(model.radioPanel.battery).font(.headline.monospaced())
                    Text(model.radioPanel.channel).font(.subheadline.monospaced())
                    Text("Power \(model.radioPanel.power.rawValue)")
                    HStack {
                        Button("Low") { model.setRadioPower(.low) }
                        Button("Med") { model.setRadioPower(.medium) }
                        Button("High") { model.setRadioPower(.high) }
                    }
                    Stepper("Volume \(model.radioPanel.volume)", value: Binding(
                        get: { model.radioPanel.volume },
                        set: { model.setRadioVolume($0) }
                    ), in: 0...15)
                    ForEach(model.radioPanel.channels, id: \.id) { channel in
                        Button("\(channel.id) \(channel.name) \(String(format: "%.3f", channel.receiveMHz))") {
                            model.selectRadioChannel(channel.id)
                        }
                    }
                    if model.radioPanel.callingWarning && model.operatingMode == .team {
                        Text("This radio is on 144.390, the public APRS calling frequency.")
                            .foregroundStyle(FieldTheme.warn)
                    }
                }
                Text(OperatorHint.part97Clear).font(.footnote)
                if !model.refusals.isEmpty {
                    Text(model.refusals.joined(separator: "\n"))
                        .font(.caption.monospaced())
                        .foregroundStyle(FieldTheme.warn)
                }
            }
            .padding(16)
        }
        .background(FieldTheme.background)
    }
}

struct StationsView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                if model.stations.isEmpty {
                    FieldEmpty(
                        title: "No stations yet",
                        detail: "Connect the radio to hear APRS. When your TAK server is reachable, stations you have already heard on RF update in place instead of appearing twice."
                    )
                }
                ForEach(model.stations) { station in
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text(station.callsign).font(.headline.monospaced()).foregroundStyle(FieldTheme.text)
                            Spacer()
                            Text(station.sources.map(\.rawValue).sorted().joined(separator: "+").uppercased())
                                .font(.caption2.weight(.bold))
                                .foregroundStyle(FieldTheme.background)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(FieldTheme.amber)
                        }
                        if let lat = station.latitude, let lon = station.longitude {
                            Text(String(format: "%.5f, %.5f", lat, lon))
                                .font(.caption.monospaced())
                                .foregroundStyle(FieldTheme.dim)
                        }
                        if !station.comment.isEmpty {
                            Text(station.comment).font(.subheadline).foregroundStyle(FieldTheme.text)
                        }
                    }
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(FieldTheme.panel)
                }
            }
            .padding(16)
        }
        .background(FieldTheme.background)
    }
}

struct LogView: View {
    @EnvironmentObject private var model: AppModel
    @State private var showTX = false

    var body: some View {
        VStack(spacing: 0) {
            Picker("Log", selection: $showTX) {
                Text("Heard").tag(false)
                Text("Transmitted").tag(true)
            }
            .pickerStyle(.segmented)
            .padding(12)
            ScrollView {
                VStack(alignment: .leading, spacing: 8) {
                    if showTX {
                        if model.txLog.isEmpty {
                            FieldEmpty(title: "Nothing transmitted", detail: "Every frame that goes to the radio is listed here. A blank callsign cannot key the transmitter.")
                        }
                        ForEach(model.txLog) { entry in
                            VStack(alignment: .leading, spacing: 4) {
                                Text(entry.summary).foregroundStyle(FieldTheme.text)
                                Text(entry.monitor).font(.caption.monospaced()).foregroundStyle(FieldTheme.dim)
                                Text(entry.hex).font(.caption2.monospaced()).foregroundStyle(FieldTheme.amber).lineLimit(3)
                            }
                            .padding(10)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(FieldTheme.panel)
                        }
                    } else {
                        if model.packetLog.isEmpty {
                            FieldEmpty(title: "The log is empty", detail: "Heard packets, queued server traffic, and refusals show up here.")
                        }
                        ForEach(model.packetLog) { entry in
                            VStack(alignment: .leading, spacing: 2) {
                                Text(entry.direction.uppercased()).font(.caption2.weight(.bold)).foregroundStyle(FieldTheme.amber)
                                Text(entry.summary).font(.caption.monospaced()).foregroundStyle(FieldTheme.text)
                            }
                            .padding(10)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(FieldTheme.panel)
                        }
                    }
                }
                .padding(.horizontal, 12)
            }
        }
        .background(FieldTheme.background)
    }
}

private struct PendingTeamKey {
    var shareText: String
    var title: String
    var message: String
    var confirmTitle: String
    var destructive: Bool
}

private enum SettingsDialog {
    case emergency
    case rotate
    case pending(PendingTeamKey)
    case notice(String)

    var title: String {
        switch self {
        case .emergency: "Emergency encryption"
        case .rotate: "Create a new team key?"
        case .pending(let pending): pending.title
        case .notice: "Team key"
        }
    }

    var message: String {
        switch self {
        case .emergency:
            OperatorHint.emergencyEncryptionWarning
        case .rotate:
            "Phones that still have the current key cannot read new traffic until they scan this one. The previous key stays on this phone so older packets still open."
        case .pending(let pending):
            pending.message
        case .notice(let text):
            text
        }
    }
}

struct SettingsView: View {
    @EnvironmentObject private var model: AppModel
    @State private var importing = false
    @State private var showTeamKey = false
    @State private var showScanner = false
    @State private var showPaste = false
    @State private var queuedImport: String?
    @State private var dialog: SettingsDialog?

    var body: some View {
        Form {
            Section("Team") {
                Picker("Mode", selection: $model.operatingMode) {
                    Text("Team only").tag(OperatingMode.team)
                    Text("Public APRS").tag(OperatingMode.publicAPRS)
                }
                Text(OperatorHint.part97Clear).font(.footnote)
                if model.operatingMode == .team {
                    TextField("Team channel MHz", text: $model.teamChannel)
                        .keyboardType(.decimalPad)
                    TextField("Add callsign", text: $model.rosterEntry)
                        .textInputAutocapitalization(.characters)
                        .autocorrectionDisabled()
                    Button("Add to roster") { model.addRosterCallsign() }
                    Text(model.engine.config.rosterCallsigns.joined(separator: ", "))
                        .font(.caption.monospaced())
                    Toggle("Emergency encryption", isOn: Binding(
                        get: { model.emergencyEncryption },
                        set: { enabled in
                            if enabled { dialog = .emergency }
                            else { model.setEmergencyEncryption(false) }
                        }
                    ))
                    if model.teamKeyCheckCode.isEmpty {
                        Text("This phone has no team key yet. Turn on emergency encryption, or create a key, then show the QR so the team can share it.")
                            .font(.footnote)
                    } else {
                        Text("Check code \(model.teamKeyCheckCode)")
                            .font(.body.monospaced())
                        Text(OperatorHint.teamKeyCheckHint)
                            .font(.footnote)
                    }
                    Button("Show team key QR") { showTeamKey = true }
                        .disabled(model.teamKeyShareText() == nil)
                    Button("Scan a team key") { showScanner = true }
                    Button("Paste a team key") { showPaste = true }
                    Button("New team key") {
                        if model.teamKeyCheckCode.isEmpty {
                            model.rotateTeamKey()
                        } else {
                            dialog = .rotate
                        }
                    }
                    if !model.encryptionLog.isEmpty {
                        Text(model.encryptionLog).font(.caption2.monospaced())
                    }
                }
            }
            Section("Operator") {
                TextField("Callsign", text: $model.callsign)
                    .textInputAutocapitalization(.characters)
                    .autocorrectionDisabled()
                Stepper("SSID \(model.ssid == 0 ? "none" : String(model.ssid))", value: $model.ssid, in: 0...15)
                Text("Leave this blank until it is your own callsign. Josh Howard uses WA7BRM-7. The app will not transmit until a callsign is set.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            Section("Beacon") {
                Toggle("Beacon my position", isOn: $model.beaconEnabled)
                TextField("Comment", text: $model.comment)
                TextField("Path", text: $model.path)
                    .textInputAutocapitalization(.characters)
                    .autocorrectionDisabled()
                Picker("Symbol", selection: $model.symbol) {
                    Text("Person").tag("[")
                    Text("Car").tag(">")
                    Text("Truck").tag("k")
                    Text("House").tag("-")
                }
            }
            Section("iTAK") {
                Text(model.localConnect).font(.body.monospaced())
                Text(OperatorHint.addToITAKOnce).font(.footnote)
                ShareLink(item: model.packageFile()) {
                    Label("Add to iTAK", systemImage: "square.and.arrow.up")
                }
            }
            Section("Your TAK server") {
                Text(model.upstreamLink.label)
                    .font(.body.monospaced())
                TextField("Host", text: $model.upstreamHost)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                TextField("Port", text: $model.upstreamPort)
                    .keyboardType(.numberPad)
                Toggle("TLS", isOn: $model.upstreamTLS)
                Toggle("Show the whole server map", isOn: $model.mirrorServer)
                Text("iTAK does not get this address. The bridge uses it when the phone can reach it, and queues when it cannot.")
                    .font(.footnote)
                Button("Import data package") { importing = true }
                if model.needsCertificatePassword {
                    SecureField("Certificate password", text: $model.certificatePassword)
                    Button("Unlock certificates") { model.unlockCertificates() }
                }
                if !model.importNote.isEmpty {
                    Text(model.importNote).font(.footnote)
                }
            }
            Section("Part 97") {
                Toggle("Allow other people's chat onto RF", isOn: $model.allowThirdParty)
                Text("Off by default. Amateur radio is not encrypted here. TLS to your TAK server is on the internet, not on the air.")
                    .font(.footnote)
            }
            Section("About") {
                Text("\(UVBridgeCore.name) \(UVBridgeCore.version)")
                Text("\(UVBridgeCore.maintainer), \(UVBridgeCore.maintainerCallsign) (\(UVBridgeCore.maintainerLicenseClass)), \(UVBridgeCore.maintainerQTH).")
                Text("Apache-2.0. An open bridge for iTAK and a BLE KISS radio. Not affiliated with TAK, iTAK, or BTECH.")
                    .font(.footnote)
            }
        }
        .scrollContentBackground(.hidden)
        .background(FieldTheme.background)
        .onChange(of: model.callsign) { _, _ in model.saveSettings() }
        .onChange(of: model.ssid) { _, _ in model.saveSettings() }
        .onChange(of: model.path) { _, _ in model.saveSettings() }
        .onChange(of: model.comment) { _, _ in model.saveSettings() }
        .onChange(of: model.symbol) { _, _ in model.saveSettings() }
        .onChange(of: model.beaconEnabled) { _, _ in model.saveSettings() }
        .onChange(of: model.upstreamHost) { _, _ in model.saveSettings() }
        .onChange(of: model.upstreamPort) { _, _ in model.saveSettings() }
        .onChange(of: model.upstreamTLS) { _, _ in model.saveSettings() }
        .onChange(of: model.mirrorServer) { _, _ in model.saveSettings() }
        .onChange(of: model.allowThirdParty) { _, _ in model.saveSettings() }
        .onChange(of: model.operatingMode) { _, mode in
            model.path = TeamPolicy.defaultPath(for: mode)
            if mode != .team { model.emergencyEncryption = false }
            model.saveSettings()
        }
        .onChange(of: model.teamChannel) { _, _ in model.saveSettings() }
        .alert(
            Text(dialog?.title ?? ""),
            isPresented: Binding(get: { dialog != nil }, set: { if !$0 { dialog = nil } }),
            presenting: dialog
        ) { dialog in
            switch dialog {
            case .emergency:
                Button("Enable", role: .destructive) { model.setEmergencyEncryption(true) }
                Button("Cancel", role: .cancel) { model.emergencyEncryption = false }
            case .rotate:
                Button("Create", role: .destructive) { model.rotateTeamKey() }
                Button("Cancel", role: .cancel) {}
            case .pending(let pending):
                if pending.destructive {
                    Button(pending.confirmTitle, role: .destructive) { model.importTeamKey(pending.shareText) }
                } else {
                    Button(pending.confirmTitle) { model.importTeamKey(pending.shareText) }
                }
                Button("Cancel", role: .cancel) {}
            case .notice:
                Button("OK", role: .cancel) {}
            }
        } message: { dialog in
            Text(dialog.message)
        }
        .sheet(isPresented: $showTeamKey) {
            if let shareText = model.teamKeyShareText() {
                TeamKeyShareSheet(shareText: shareText, checkCode: model.teamKeyCheckCode)
            }
        }
        .sheet(isPresented: $showScanner, onDismiss: consumeQueuedImport) {
            TeamKeyScannerSheet { code in
                queuedImport = code
                showScanner = false
            }
        }
        .sheet(isPresented: $showPaste, onDismiss: consumeQueuedImport) {
            TeamKeyPasteSheet { text in
                queuedImport = text
            }
        }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.zip]) { result in
            guard case .success(let url) = result else { return }
            let accessed = url.startAccessingSecurityScopedResource()
            defer { if accessed { url.stopAccessingSecurityScopedResource() } }
            if let data = try? Data(contentsOf: url) {
                model.importServerPackage(data)
            }
        }
    }

    private func consumeQueuedImport() {
        guard let queuedImport else { return }
        self.queuedImport = nil
        guard let key = TeamKey.parseShareText(queuedImport) else {
            dialog = .notice("That is not a team key. Nothing was changed.")
            return
        }
        if model.isCurrentTeamKey(key.shareText) {
            dialog = .notice("This phone already has that team key. Check code \(key.checkCode).")
            return
        }
        let current = model.teamKeyCheckCode
        if current.isEmpty {
            dialog = .pending(PendingTeamKey(
                shareText: key.shareText,
                title: "Save this team key?",
                message: "The check code is \(key.checkCode). Compare it with the other phone before saving. Anyone with this key can read the team's encrypted traffic.",
                confirmTitle: "Save",
                destructive: false
            ))
        } else {
            dialog = .pending(PendingTeamKey(
                shareText: key.shareText,
                title: "Replace the team key?",
                message: "This phone's check code is \(current). The new check code is \(key.checkCode). Compare them before replacing. Anyone with this key can read the team's encrypted traffic. The previous key stays on this phone so older packets still open.",
                confirmTitle: "Replace",
                destructive: true
            ))
        }
    }
}
