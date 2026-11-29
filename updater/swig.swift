import Foundation

@main
struct SwigCheck {
    static func main() {
        runCheck(CheckConfig(
            formula: "swig",
            customRelease: {
                guard let json = fetchJSON("https://pypi.org/pypi/swig/json"),
                      let version = json["info"] as? [String: Any],
                      let stable = version["version"] as? String,
                      let urls = json["urls"] as? [[String: Any]],
                      let wheel = urls.first(where: {
                          ($0["filename"] as? String)?.contains("macosx_10_9_universal2.whl") == true
                      }),
                      let url = wheel["url"] as? String,
                      let digests = wheel["digests"] as? [String: Any],
                      let sha = digests["sha256"] as? String else { return nil }
                return UpstreamRelease(version: stable, downloadURL: url, sha256: sha)
            }
        ))
    }
}
