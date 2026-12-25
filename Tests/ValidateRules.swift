import Cocoa
import WebKit

let app = NSApplication.shared
let path = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "Blocker/blockerList.json"
let json = try String(contentsOfFile: path, encoding: .utf8)
let rules = try JSONSerialization.jsonObject(with: Data(json.utf8)) as! [[String: Any]]
var seenPatterns = Set<String>()
let filters = rules.compactMap { rule -> NSRegularExpression? in
    guard let action = rule["action"] as? [String: Any], action["type"] as? String == "block",
          let trigger = rule["trigger"] as? [String: Any], let pattern = trigger["url-filter"] as? String else { return nil }
    precondition(trigger["load-type"] as? [String] == ["third-party"])
    precondition(seenPatterns.insert(pattern).inserted, "Duplicate rule: \(pattern)")
    return try! NSRegularExpression(pattern: pattern, options: .caseInsensitive)
}
func matches(_ url: String) -> Bool {
    filters.contains { $0.firstMatch(in: url, range: NSRange(url.startIndex..., in: url)) != nil }
}
let adURLs = ["https://pagead2.googlesyndication.com/pagead/js/adsbygoogle.js", "https://ad.doubleclick.net/ad.js", "https://ads.pubmatic.com:443/ad", "https://www.google-analytics.com/collect", "https://securepubads.g.doubleclick.net/tag/js/gpt.js", "https://s2.mdznads.com/webtekno.com.js", "https://an.yandex.ru/system/context.js", "https://static.virgul.com/theme/mockups/ads/bigmedya.js", "https://6a8f1730ee3554e9ffb92f88-bmag_tr.advertune.com/adview", "https://bat.bing.com/bat.js", "https://mc.yandex.com/metrika/tag.js", "https://imasdk.googleapis.com/js/sdkloader/ima3.js", "wss://mc.yandex.ru/solid.ws", "ws://ads.pubmatic.com/socket"]
for url in adURLs {
    precondition(matches(url), "Missed ad URL: \(url)")
}
let ordinaryURLs = ["https://example.com/?next=doubleclick.net/ad", "https://notdoubleclick.net/a", "https://doubleclick.net.example.com/a", "https://www.google.com/search?q=hello", "https://cdn.example.com/image.jpg", "https://www.webtekno.com/", "https://yandex.ru/search", "https://www.bing.com/search?q=hello", "https://www.linkedin.com/feed/", "https://notturn.com/", "https://head.gt.example.com/", "wss://chat.example.com/socket"]
for url in ordinaryURLs {
    precondition(!matches(url), "Incorrectly matched: \(url)")
}
let id = "SadeBlock.validation.\(UUID().uuidString)"
WKContentRuleListStore.default().compileContentRuleList(forIdentifier: id, encodedContentRuleList: json) { result, error in
    guard result != nil, error == nil else {
        fputs("WebKit compile failed: \(String(describing: error))\n", stderr)
        exit(1)
    }
    WKContentRuleListStore.default().removeContentRuleList(forIdentifier: id) { error in
        guard error == nil else { exit(1) }
        print("PASS: \(rules.count) rules compiled by WebKit; \(adURLs.count + ordinaryURLs.count) positive/negative URL cases passed.")
        exit(0)
    }
}
DispatchQueue.main.asyncAfter(deadline: .now() + 30) {
    fputs("WebKit validation timed out\n", stderr)
    exit(1)
}
app.run()
