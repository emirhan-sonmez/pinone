import SwiftUI

struct SettingsScreen: View {
    let model: AppModel
    @AppStorage("datasheetOpenMode") private var datasheetModeRaw: String = DatasheetOpenMode.inApp.rawValue

    private var appVersion: String {
        let short = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0.1"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
        return "\(short) (\(build))"
    }

    var body: some View {
        List {
            Section("Datasheets") {
                Picker("Open datasheets in", selection: $datasheetModeRaw) {
                    ForEach(DatasheetOpenMode.allCases) { mode in
                        Text(mode.title).tag(mode.rawValue)
                    }
                }
                .pickerStyle(.inline)
                .listRowBackground(Palette.surface)
            }

            Section("Data Source") {
                LabeledContent("Catalog", value: model.store.isLocalBundled ? "Bundled sample data" : "Pin One server")
                    .listRowBackground(Palette.surface)
                LabeledContent("Parts indexed", value: "\(model.indexEntries.count)")
                    .listRowBackground(Palette.surface)
                if let status = model.dataStatus {
                    LabeledContent("Data version", value: status.version ?? "offline")
                        .listRowBackground(Palette.surface)
                    LabeledContent("Parts saved offline", value: "\(status.cachedParts)")
                        .listRowBackground(Palette.surface)
                }
                Button("Clear recent lookups", role: .destructive) {
                    model.clearRecents()
                }
                .disabled(model.recentIds.isEmpty)
                .listRowBackground(Palette.surface)
            }

            Section("About") {
                LabeledContent("App", value: "Pin One")
                    .listRowBackground(Palette.surface)
                LabeledContent("Version", value: appVersion)
                    .listRowBackground(Palette.surface)
                LabeledContent("License", value: "MIT")
                    .listRowBackground(Palette.surface)

                VStack(alignment: .leading, spacing: 8) {
                    Text("MIT License")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Palette.primaryText)
                    Text(Self.mitLicenseText)
                        .font(.system(.caption2, design: .monospaced))
                        .foregroundStyle(Palette.secondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.vertical, 6)
                .listRowBackground(Palette.surface)
            }
        }
        .scrollContentBackground(.hidden)
        .background(Palette.background)
        .navigationTitle("Settings")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(Palette.background, for: .navigationBar)
    }

    private static let mitLicenseText = """
Permission is hereby granted, free of charge, to any person obtaining a copy of this software and associated documentation files (the "Software"), to deal in the Software without restriction, including without limitation the rights to use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies of the Software, and to permit persons to whom the Software is furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT.
"""
}
