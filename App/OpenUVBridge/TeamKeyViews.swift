// Copyright 2026 Josh Howard
// SPDX-License-Identifier: Apache-2.0

import AVFoundation
import CoreImage
import SwiftUI
import UIKit
import UniformTypeIdentifiers
import UVBridgeCore

enum TeamKeyQR {
    static func image(for text: String) -> UIImage? {
        guard let filter = CIFilter(name: "CIQRCodeGenerator") else { return nil }
        filter.setValue(Data(text.utf8), forKey: "inputMessage")
        filter.setValue("M", forKey: "inputCorrectionLevel")
        guard let output = filter.outputImage else { return nil }
        let scaled = output.transformed(by: CGAffineTransform(scaleX: 12, y: 12))
        let context = CIContext()
        guard let cg = context.createCGImage(scaled, from: scaled.extent) else { return nil }
        return UIImage(cgImage: cg)
    }
}

struct TeamKeyShareSheet: View {
    let shareText: String
    let checkCode: String
    @Environment(\.dismiss) private var dismiss
    @State private var captured = false
    @State private var copied = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text(OperatorHint.teamKeyShareWarning)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(FieldTheme.warn)
                        .padding(12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(FieldTheme.panel)
                    Group {
                        if captured {
                            Text("The QR code is hidden while the screen is recorded or mirrored.")
                                .font(.subheadline)
                                .foregroundStyle(FieldTheme.text)
                                .frame(maxWidth: .infinity, minHeight: 220)
                        } else if let image = TeamKeyQR.image(for: shareText) {
                            Image(uiImage: image)
                                .interpolation(.none)
                                .resizable()
                                .scaledToFit()
                                .frame(maxWidth: 280)
                                .padding(12)
                                .background(Color.white)
                                .accessibilityLabel("Team key QR code")
                        }
                    }
                    .privacySensitive()
                    .frame(maxWidth: .infinity)
                    Text("Check code")
                        .font(.caption)
                        .foregroundStyle(FieldTheme.dim)
                    Text(checkCode)
                        .font(.title.monospaced().weight(.semibold))
                        .foregroundStyle(FieldTheme.text)
                    Text(OperatorHint.teamKeyCheckHint)
                        .font(.footnote)
                        .foregroundStyle(FieldTheme.dim)
                    ShareLink(item: shareText) {
                        Label("Share as text", systemImage: "square.and.arrow.up")
                    }
                    Button(copied ? "Copied for two minutes" : "Copy key text") {
                        UIPasteboard.general.setItems(
                            [[UTType.utf8PlainText.identifier: shareText]],
                            options: [
                                .localOnly: true,
                                .expirationDate: Date().addingTimeInterval(120),
                            ]
                        )
                        copied = true
                    }
                    Text("Share as text and Copy are the same key as the QR code. Copy stays on this phone and expires in two minutes. The key is not written to the log.")
                        .font(.footnote)
                        .foregroundStyle(FieldTheme.dim)
                }
                .padding(16)
            }
            .background(FieldTheme.background)
            .navigationTitle("Team key")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .onAppear { captured = Self.screenIsCaptured }
            .onReceive(NotificationCenter.default.publisher(for: UIScreen.capturedDidChangeNotification)) { note in
                if let screen = note.object as? UIScreen {
                    captured = screen.isCaptured
                } else {
                    captured = Self.screenIsCaptured
                }
            }
        }
    }

    private static var screenIsCaptured: Bool {
        UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .contains { $0.screen.isCaptured }
    }
}

struct TeamKeyPasteSheet: View {
    var onSubmit: (String) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var text = ""

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 12) {
                Text("Paste the UVBKEY1 text from a teammate. That text is the key. It is not written to the log.")
                    .font(.subheadline)
                    .foregroundStyle(FieldTheme.dim)
                TextEditor(text: $text)
                    .font(.body.monospaced())
                    .scrollContentBackground(.hidden)
                    .padding(8)
                    .frame(minHeight: 140)
                    .background(FieldTheme.panel)
                    .foregroundStyle(FieldTheme.text)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
                    .privacySensitive()
                Button("Continue") {
                    let pasted = text
                    text = ""
                    onSubmit(pasted)
                    dismiss()
                }
                .disabled(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                Spacer()
            }
            .padding(16)
            .background(FieldTheme.background)
            .navigationTitle("Paste team key")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
    }
}

struct TeamKeyScannerSheet: View {
    var onCode: (String) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var denied = false
    @State private var unavailable = false
    @State private var ready = false

    var body: some View {
        NavigationStack {
            ZStack {
                FieldTheme.background.ignoresSafeArea()
                if unavailable {
                    scannerMessage("This device has no camera. Paste the team key instead.")
                } else if denied {
                    scannerMessage("Camera access is off. Turn it on in Settings, or paste the team key instead.")
                } else if ready {
                    TeamKeyCameraPreview { code in
                        onCode(code)
                    }
                    .ignoresSafeArea(edges: .bottom)
                    VStack {
                        Spacer()
                        Text("Point the camera at a teammate's team-key QR. Only scan a code from someone on your team.")
                            .font(.footnote)
                            .foregroundStyle(FieldTheme.text)
                            .padding(12)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(FieldTheme.panel.opacity(0.94))
                    }
                }
            }
            .navigationTitle("Scan team key")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
            .task { await prepare() }
        }
    }

    private func scannerMessage(_ text: String) -> some View {
        Text(text)
            .font(.subheadline)
            .foregroundStyle(FieldTheme.text)
            .padding(24)
    }

    private func prepare() async {
        guard UIImagePickerController.isSourceTypeAvailable(.camera) else {
            unavailable = true
            return
        }
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            ready = true
        case .notDetermined:
            let allowed = await AVCaptureDevice.requestAccess(for: .video)
            if allowed { ready = true } else { denied = true }
        default:
            denied = true
        }
    }
}

private struct TeamKeyCameraPreview: UIViewControllerRepresentable {
    var onCode: @MainActor (String) -> Void

    func makeUIViewController(context: Context) -> TeamKeyScannerController {
        let controller = TeamKeyScannerController()
        controller.onCode = onCode
        return controller
    }

    func updateUIViewController(_ controller: TeamKeyScannerController, context: Context) {
        controller.onCode = onCode
    }
}

/// The capture session is started off the main thread. The box is the only
/// object that crosses that queue.
private final class TeamKeyCapture: @unchecked Sendable {
    let session = AVCaptureSession()
    private let queue = DispatchQueue(label: "net.wa7brm.openuvbridge.team-key-scan")

    func start() {
        queue.async { [session] in
            if !session.isRunning { session.startRunning() }
        }
    }

    func stop() {
        queue.async { [session] in
            if session.isRunning { session.stopRunning() }
        }
    }
}

final class TeamKeyScannerController: UIViewController, AVCaptureMetadataOutputObjectsDelegate {
    var onCode: (@MainActor (String) -> Void)?
    private let capture = TeamKeyCapture()
    private var preview: AVCaptureVideoPreviewLayer?
    private var delivered = false

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        let session = capture.session
        guard let device = AVCaptureDevice.default(for: .video),
              let input = try? AVCaptureDeviceInput(device: device),
              session.canAddInput(input)
        else { return }
        session.addInput(input)
        let output = AVCaptureMetadataOutput()
        guard session.canAddOutput(output) else { return }
        session.addOutput(output)
        output.setMetadataObjectsDelegate(self, queue: .main)
        output.metadataObjectTypes = [.qr]
        let layer = AVCaptureVideoPreviewLayer(session: session)
        layer.videoGravity = .resizeAspectFill
        layer.frame = view.bounds
        view.layer.addSublayer(layer)
        preview = layer
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        preview?.frame = view.bounds
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        capture.start()
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        capture.stop()
    }

    nonisolated func metadataOutput(
        _ output: AVCaptureMetadataOutput,
        didOutput metadataObjects: [AVMetadataObject],
        from connection: AVCaptureConnection
    ) {
        let value = metadataObjects.compactMap { $0 as? AVMetadataMachineReadableCodeObject }.first?.stringValue
        guard let value else { return }
        MainActor.assumeIsolated {
            guard !self.delivered else { return }
            self.delivered = true
            self.onCode?(value)
        }
    }
}
