import SwiftUI
import UniformTypeIdentifiers

@main
struct MarginVoiceiOSApp: App {
    @StateObject private var appState = IOSAppState()

    var body: some Scene {
        WindowGroup {
            IOSRootView(appState: appState)
        }
    }
}

struct IOSRootView: View {
    @ObservedObject var appState: IOSAppState

    private var importTypes: [UTType] {
        var types: [UTType] = [.plainText, .pdf]
        if let md = UTType(filenameExtension: "md") {
            types.append(md)
        }
        return types
    }

    var body: some View {
        NavigationStack {
            ZStack(alignment: .bottom) {
                IOSReaderView(appState: appState)
                IOSVoiceBar(appState: appState)
            }
            .navigationTitle(appState.currentDocument?.title ?? "MarginVoice")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItemGroup(placement: .topBarLeading) {
                    Button {
                        appState.isLibraryPresented = true
                    } label: {
                        Image(systemName: "books.vertical")
                    }
                    .accessibilityLabel("Library")

                    Button {
                        appState.isSettingsPresented = true
                    } label: {
                        Image(systemName: "gearshape")
                    }
                    .accessibilityLabel("Settings")
                }

                ToolbarItemGroup(placement: .topBarTrailing) {
                    Button {
                        appState.isMarginaliaPresented = true
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "text.bubble")
                            if !appState.anchoredNotes.isEmpty {
                                Text("\(appState.anchoredNotes.count)")
                                    .font(.caption.weight(.bold))
                            }
                        }
                    }
                    .accessibilityLabel("Marginalia Notes")
                }
            }
        }
        .sheet(isPresented: $appState.isLibraryPresented) {
            IOSLibrarySheet(appState: appState)
        }
        .sheet(isPresented: $appState.isMarginaliaPresented) {
            IOSMarginaliaSheet(appState: appState)
        }
        .sheet(isPresented: $appState.isPasteSheetPresented) {
            IOSPasteArticleSheet { title, content in
                appState.openPastedArticle(title: title, content: content)
            }
        }
        .sheet(isPresented: $appState.isSettingsPresented) {
            IOSSettingsSheet(appState: appState)
        }
        .fileImporter(
            isPresented: $appState.isFileImporterPresented,
            allowedContentTypes: importTypes,
            allowsMultipleSelection: false
        ) { result in
            switch result {
            case .success(let urls):
                if let url = urls.first {
                    appState.importFile(from: url)
                }
            case .failure(let error):
                appState.errorMessage = error.localizedDescription
            }
        }
        .alert(
            "MarginVoice",
            isPresented: Binding(
                get: { appState.errorMessage != nil },
                set: { if !$0 { appState.errorMessage = nil } }
            )
        ) {
            Button("OK", role: .cancel) {
                appState.errorMessage = nil
            }
        } message: {
            Text(appState.errorMessage ?? "")
        }
    }
}
