import Flutter
import UIKit
import GoogleMaps

@main
@objc class AppDelegate: FlutterAppDelegate {
    override func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
    ) -> Bool {
        
        if let path = Bundle.main.path(forResource: ".env", ofType: nil) {
            print("Found .env file at: \(path)")
            do {
                let content = try String(contentsOfFile: path)
                let lines = content.components(separatedBy: .newlines)
                for line in lines {
                    let trimmedLine = line.trimmingCharacters(in: .whitespacesAndNewlines)
                    if trimmedLine.hasPrefix("GOOGLE_MAPS_API_KEY=") {
                        let apiKey = String(trimmedLine.dropFirst("GOOGLE_MAPS_API_KEY=".count))
                        print("Setting API key: \(apiKey)")
                        GMSServices.provideAPIKey(apiKey)
                        break
                    }
                }
            } catch {
                print("Error reading .env file: \(error)")
            }
        } else {
            print(".env file not found in bundle")
        }
        
        GeneratedPluginRegistrant.register(with: self)
        return super.application(application, didFinishLaunchingWithOptions: launchOptions)
    }
}
