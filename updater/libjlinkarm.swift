import Foundation

@main
struct LibjlinkarmCheck {
    static func main() {
        runCheck(CheckConfig(
            formula: "libjlinkarm",
            downloadURL: { _ in "https://www.segger.com/downloads/jlink/JLink_MacOSX.pkg" },
            customRelease: {
                let pageURL = "https://www.segger.com/downloads/jlink/"
                let downloadURL = "https://www.segger.com/downloads/jlink/JLink_MacOSX.pkg"
                let (status, body) = curlText(pageURL, timeout: 120)
                guard status == 0 else { return nil }

                let html = body.replacingOccurrences(of: "&quot;", with: "\"")
                guard let markerRange = html.range(of: #""filename_generic":"JLink_MacOSX.pkg""#) else {
                    return nil
                }
                let tail = html[markerRange.lowerBound...]
                guard let filename = Self.capture(#""filename":"([^"]+)""#, in: String(tail)),
                      filename.contains("x86_64"),
                      let version = Self.capture(#""version":"V([0-9]+(?:\.[0-9]+)+)""#, in: String(tail)) else {
                    return nil
                }

                let formula = (try? String(contentsOfFile: "Formula/libjlinkarm.rb", encoding: .utf8)) ?? ""
                if currentVersion(in: formula) == version {
                    return UpstreamRelease(version: version, downloadURL: downloadURL, sha256: nil)
                }

                guard let tmp = curlDownload(downloadURL, postData: [
                    "accept_license_agreement": "accepted",
                    "submit": "Download software",
                ]), let sha = sha256(ofFile: tmp) else { return nil }
                try? FileManager.default.removeItem(atPath: tmp)
                return UpstreamRelease(version: version, downloadURL: downloadURL, sha256: sha)
            }
        ))
    }

    private static func capture(_ pattern: String, in text: String) -> String? {
        guard let regex = try? NSRegularExpression(pattern: pattern),
              let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..<text.endIndex, in: text)),
              let range = Range(match.range(at: 1), in: text) else { return nil }
        return String(text[range])
    }
}
