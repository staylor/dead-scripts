#if os(tvOS)
import DeadSheetsKit
import SwiftUI

/// A tab per category across the top, plus the system search tab.
struct TVRootView: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> UITabBarController {
        let controller = UITabBarController()
        let catalog = context.environment.catalog
        let setTabBarHidden: (Bool) -> Void = { [weak controller] hidden in
            controller?.setTabBarHidden(hidden, animated: !UIAccessibility.isReduceMotionEnabled)
        }
        func tabContent(for category: LibraryCategory?) -> UIViewController {
            let root = TVTab(category: category, setTabBarHidden: setTabBarHidden)
            let host = UIHostingController(rootView: root.environment(\.catalog, catalog))
            // The native tab transition inserts a snapshot here. UIKit owns this view and SwiftUI owns its child.
            let container = UIViewController()
            container.addChild(host)
            host.view.frame = container.view.bounds
            host.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            container.view.addSubview(host.view)
            host.didMove(toParent: container)
            return container
        }
        controller.tabs =
            LibraryCategory.browsable.map { category in
                UITab(title: category.title, image: UIImage(systemName: category.systemImage), identifier: category.rawValue) { _ in
                    tabContent(for: category)
                }
            } + [UISearchTab { _ in tabContent(for: nil) }]
        return controller
    }

    func updateUIViewController(_ controller: UITabBarController, context: Context) {}
}

private struct TVTab: View {
    let category: LibraryCategory?
    let setTabBarHidden: (Bool) -> Void
    @State private var searchText = ""

    var body: some View {
        NavigationStack {
            TVTabRoot(category: category, searchText: $searchText)
                .navigationDestination(for: LibraryRoute.self) { route in
                    TVRouteScreen(route: route)
                }
                .navigationDestination(for: Song.self) { song in
                    TVSheetScreen(song: song)
                        .onAppear { setTabBarHidden(true) }
                        .onDisappear { setTabBarHidden(false) }
                }
        }
    }
}

private struct TVTabRoot: View {
    /// nil on the Search tab.
    let category: LibraryCategory?
    @Binding var searchText: String

    var body: some View {
        if let category {
            switch category {
            case .albums:
                TVAlbumGrid()
            case .artists, .singers, .writers:
                TVPeopleGrid(category: category)
            case .songs, .covers, .setlists:
                LibraryList(category: category, searchText: "", selection: .constant(nil))
            }
        } else {
            LibraryList(category: .songs, searchText: searchText, selection: .constant(nil))
                .searchable(text: $searchText, prompt: LibraryCategory.songs.searchPrompt)
        }
    }
}
#endif
