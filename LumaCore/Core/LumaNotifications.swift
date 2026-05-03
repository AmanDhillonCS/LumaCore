import Foundation

extension Notification.Name {
    /// Posted when a project is opened so the UI can show the analysis workspace.
    static let lumaSwitchToAnalysis = Notification.Name("lumaSwitchToAnalysis")
    /// Return to the feature hub from the main menu.
    static let lumaSwitchToHub = Notification.Name("lumaSwitchToHub")
}
