import SwiftUI

/// Settings card for Mac mini sync (SYNC_SPEC.md). Off until an address is entered.
struct SyncSettingsView: View {
    @Environment(AppModel.self) private var model
    @State private var address = SyncConfig.baseURL?.absoluteString ?? ""
    @State private var token = SyncConfig.token ?? ""

    var body: some View {
        VStack(alignment: .leading, spacing: Space.s) {
            Label("Sync with the Mac mini", systemImage: "arrow.triangle.2.circlepath")
                .font(Typo.headline)
                .foregroundStyle(Theme.ink)
            TextField("Server address, like http://mini.local:8765", text: $address)
                .textFieldStyle(.roundedBorder)
                .autocorrectionDisabled()
                #if os(iOS)
                .textInputAutocapitalization(.never)
                .keyboardType(.URL)
                #endif
                .accessibilityLabel("Sync server address")
            SecureField("Sync token from the Mac mini", text: $token)
                .textFieldStyle(.roundedBorder)
                .accessibilityLabel("Sync token")
            HStack {
                Button("Save and sync") {
                    SyncConfig.baseURL = URL(string: address.trimmingCharacters(in: .whitespaces))
                    SyncConfig.token = token.trimmingCharacters(in: .whitespaces)
                    model.syncSoon()
                }
                .buttonStyle(.borderedProminent)
                .frame(minHeight: Hit.min)
                Spacer()
                Text(statusText)
                    .font(.footnote)
                    .foregroundStyle(Theme.inkSoft)
                    .multilineTextAlignment(.trailing)
            }
        }
        .padding(.horizontal, Space.l)
        .padding(.vertical, Space.m)
        .cardSurface()
    }

    private var statusText: String {
        switch model.syncStatus {
        case .off: "Off"
        case .syncing: "Syncing"
        case .ok(let d): "Synced " + d.formatted(date: .omitted, time: .shortened)
        case .failed(let why): "Not synced. " + why
        }
    }
}
