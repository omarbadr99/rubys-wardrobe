import SwiftData
import SwiftUI
import UniformTypeIdentifiers

/// Settings, opened from ··· in the Looks tab. Right now: backup.
struct SettingsView: View {
    var onClose: () -> Void

    @Environment(\.modelContext) private var context
    @AppStorage(BackupService.autoKey) private var autoBackup = true
    @State private var folderName: String? = BackupService.folderName
    @State private var lastBackup: Date? = BackupService.lastBackup
    @State private var importer: ImporterMode?
    @State private var showImporter = false
    @State private var restoreURL: URL?
    @State private var message: String?

    enum ImporterMode { case chooseFolder, backUpAfterChoosing, restore }

    var body: some View {
        VStack(spacing: 0) {
            TopBar {
                Button(action: onClose) {
                    Image(systemName: "chevron.left").font(.system(size: 15, weight: .light)).frame(width: 36, height: 36, alignment: .leading)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Back")
            } center: {
                Caps("Settings", size: 10, weight: .semibold)
            } trailing: {
                EmptyView()
            }
            .foregroundStyle(Theme.ink)

            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    Caps("Backup", size: 9, color: Theme.muted).padding(.top, 18).padding(.bottom, 6)
                    row("Auto backup") {
                        HStack(spacing: 10) {
                            Text("Every 3 days").font(.system(size: 12)).foregroundStyle(Theme.muted)
                            Toggle("Auto backup", isOn: $autoBackup).labelsHidden().tint(Theme.ink)
                        }
                    }
                    Button { open(.chooseFolder) } label: {
                        row("Save to") { value(folderName ?? "Choose a folder", chevron: true) }
                    }
                    .buttonStyle(.plain)
                    row("Last backup") {
                        value(lastBackup.map { $0.formatted(.relative(presentation: .named)) } ?? "Never", chevron: false)
                    }
                    Button(action: backUpNow) { row("Back up now") { EmptyView() } }
                        .buttonStyle(.plain)
                    Button { open(.restore) } label: { row("Restore") { value("", chevron: true) } }
                        .buttonStyle(.plain)
                    Text("Backs up by itself every 3 days, when the app is open, to the folder you choose (iCloud Drive is a good place). The last 5 backups are kept.")
                        .font(.system(size: 12))
                        .foregroundStyle(Theme.muted)
                        .padding(.top, 18)
                }
                .padding(.horizontal, Theme.gutter)
            }
        }
        .background(Theme.bg)
        .overlay(alignment: .bottom) {
            if let message { ToastView(text: message).padding(.bottom, 30) }
        }
        .fileImporter(isPresented: $showImporter, allowedContentTypes: [.folder]) { result in
            guard case .success(let url) = result else { return }
            switch importer {
            case .chooseFolder:
                BackupService.saveFolder(url)
                folderName = BackupService.folderName
            case .backUpAfterChoosing:
                BackupService.saveFolder(url)
                folderName = BackupService.folderName
                backUpNow()
            case .restore:
                restoreURL = url
            case nil:
                break
            }
            importer = nil
        }
        .sheet(isPresented: Binding(get: { restoreURL != nil }, set: { if !$0 { restoreURL = nil } })) {
            DeleteConfirmSheet(
                title: "Restore this backup?",
                message: "Everything in the app now will be replaced by the backup.",
                confirm: "Restore"
            ) {
                let url = restoreURL
                restoreURL = nil
                if let url { restore(url) }
            } onCancel: {
                restoreURL = nil
            }
            .presentationDetents([.height(250)])
            .presentationCornerRadius(16)
        }
    }

    private func open(_ mode: ImporterMode) {
        importer = mode
        showImporter = true
    }

    private func backUpNow() {
        guard BackupService.resolveFolder() != nil else {
            open(.backUpAfterChoosing)
            return
        }
        do {
            lastBackup = try BackupService.backUpNow(context)
            say("Backed up")
        } catch {
            say(error.localizedDescription)
        }
    }

    private func restore(_ url: URL) {
        do {
            let count = try BackupService.restore(from: url, into: context)
            say("Restored \(count) pieces")
        } catch {
            say(error.localizedDescription)
        }
    }

    private func say(_ text: String) {
        withAnimation { message = text }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.2) { withAnimation { message = nil } }
    }

    private func row<Trailing: View>(_ label: String, @ViewBuilder trailing: () -> Trailing) -> some View {
        HStack {
            Caps(label, size: 10, weight: .semibold)
            Spacer()
            trailing()
        }
        .frame(height: 52)
        .overlay(alignment: .bottom) { Rectangle().fill(Theme.line).frame(height: 1) }
        .contentShape(Rectangle())
    }

    private func value(_ text: String, chevron: Bool) -> some View {
        HStack(spacing: 6) {
            Text(text).font(.system(size: 12)).foregroundStyle(Theme.muted)
            if chevron { Image(systemName: "chevron.right").font(.system(size: 11, weight: .light)).foregroundStyle(Theme.muted) }
        }
    }
}
