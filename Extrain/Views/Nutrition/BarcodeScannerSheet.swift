//
//  BarcodeScannerSheet.swift
//  Extrain
//
//  Scans a product barcode with the camera (VisionKit) and looks it up on
//  Open Food Facts. Falls back to manual barcode entry where the live scanner
//  isn't available (e.g. the Simulator).
//

import SwiftUI
import VisionKit

struct BarcodeScannerSheet: View {
    @Environment(\.dismiss) private var dismiss
    var onResult: (OFFProduct) -> Void

    @State private var isLooking = false
    @State private var scanned = false
    @State private var manualBarcode = ""
    @State private var statusText: String?

    private var scanningSupported: Bool {
        DataScannerViewController.isSupported && DataScannerViewController.isAvailable
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                if scanningSupported {
                    ZStack(alignment: .bottom) {
                        BarcodeScannerRepresentable { code in handle(code) }
                        scannerHint
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    unsupportedView
                }

                footer
            }
            .background(ExTrainTheme.background)
            .navigationTitle("Scan Barcode")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Cancel") { dismiss() }.tint(ExTrainTheme.textSecondary)
                }
            }
        }
    }

    // MARK: - Subviews

    private var scannerHint: some View {
        Text("Point the camera at a product barcode")
            .font(.subheadline.weight(.medium))
            .foregroundStyle(.white)
            .padding(.horizontal, 16).padding(.vertical, 10)
            .background(.black.opacity(0.55), in: Capsule())
            .padding(.bottom, 24)
    }

    private var unsupportedView: some View {
        VStack(spacing: 14) {
            Image(systemName: "barcode.viewfinder")
                .font(.system(size: 44))
                .foregroundStyle(ExTrainTheme.accent)
            Text("Live scanning isn't available here")
                .font(.headline)
                .foregroundStyle(ExTrainTheme.textPrimary)
            Text("Enter the barcode number manually below to look it up.")
                .font(.subheadline)
                .foregroundStyle(ExTrainTheme.textSecondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(ExTrainTheme.screenPadding)
    }

    private var footer: some View {
        VStack(spacing: 12) {
            if let statusText {
                Text(statusText)
                    .font(.footnote)
                    .foregroundStyle(isLooking ? ExTrainTheme.textSecondary : ExTrainTheme.danger)
            }

            HStack(spacing: 10) {
                NumericField(placeholder: "Enter barcode", text: $manualBarcode, keyboard: .numberPad)
                Button {
                    handle(manualBarcode)
                } label: {
                    if isLooking {
                        ProgressView().tint(.black)
                            .frame(width: 52, height: 48)
                    } else {
                        Image(systemName: "magnifyingglass")
                            .font(.headline)
                            .foregroundStyle(.black)
                            .frame(width: 52, height: 48)
                    }
                }
                .background(ExTrainTheme.accent, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                .disabled(isLooking || manualBarcode.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
        .padding(ExTrainTheme.screenPadding)
        .background(ExTrainTheme.surface)
    }

    // MARK: - Logic

    private func handle(_ code: String) {
        let trimmed = code.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !scanned, !isLooking else { return }
        scanned = true
        Task { await lookup(trimmed) }
    }

    private func lookup(_ code: String) async {
        isLooking = true
        statusText = "Looking up \(code)…"
        defer { isLooking = false }
        do {
            if let product = try await OpenFoodFactsService.fetchProduct(barcode: code) {
                Haptics.success()
                onResult(product)
                dismiss()
            } else {
                Haptics.warning()
                statusText = "No product found for \(code)."
                scanned = false
            }
        } catch {
            Haptics.error()
            statusText = error.localizedDescription
            scanned = false
        }
    }
}

// MARK: - VisionKit data scanner

private struct BarcodeScannerRepresentable: UIViewControllerRepresentable {
    var onScan: (String) -> Void

    func makeUIViewController(context: Context) -> DataScannerViewController {
        let scanner = DataScannerViewController(
            recognizedDataTypes: [.barcode()],
            qualityLevel: .balanced,
            recognizesMultipleItems: false,
            isHighFrameRateTrackingEnabled: false,
            isHighlightingEnabled: true
        )
        scanner.delegate = context.coordinator
        return scanner
    }

    func updateUIViewController(_ uiViewController: DataScannerViewController, context: Context) {
        try? uiViewController.startScanning()
    }

    static func dismantleUIViewController(_ uiViewController: DataScannerViewController, coordinator: Coordinator) {
        uiViewController.stopScanning()
    }

    func makeCoordinator() -> Coordinator { Coordinator(onScan: onScan) }

    final class Coordinator: NSObject, DataScannerViewControllerDelegate {
        let onScan: (String) -> Void
        init(onScan: @escaping (String) -> Void) { self.onScan = onScan }

        func dataScanner(_ dataScanner: DataScannerViewController, didAdd addedItems: [RecognizedItem], allItems: [RecognizedItem]) {
            for item in addedItems {
                if case let .barcode(barcode) = item, let payload = barcode.payloadStringValue {
                    onScan(payload)
                    break
                }
            }
        }
    }
}
