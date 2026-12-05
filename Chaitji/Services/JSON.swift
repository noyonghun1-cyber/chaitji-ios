import Foundation

/// 서버 응답(딕셔너리)을 안전하게 꺼내 쓰는 도우미
struct JSON {
    let raw: [String: Any]
    init(_ raw: [String: Any]) { self.raw = raw }
    func has(_ k: String) -> Bool { raw[k] != nil }
    func isNull(_ k: String) -> Bool { raw[k] == nil || raw[k] is NSNull }
    func str(_ k: String, _ fallback: String = "") -> String {
        guard let v = raw[k], !(v is NSNull) else { return fallback }
        let s = (v as? String) ?? "\(v)"
        return s == "null" ? fallback : s
    }
    func first(_ keys: String...) -> String { keys.map { str($0) }.first { !$0.isEmpty } ?? "" }
    func int(_ k: String) -> Int { (raw[k] as? NSNumber)?.intValue ?? Int(str(k)) ?? 0 }
    func double(_ k: String) -> Double { (raw[k] as? NSNumber)?.doubleValue ?? Double(str(k)) ?? .nan }
    func bool(_ k: String, _ fallback: Bool = false) -> Bool { (raw[k] as? Bool) ?? (raw[k] as? NSNumber)?.boolValue ?? fallback }
    func strings(_ k: String) -> [String] { ((raw[k] as? [Any]) ?? []).compactMap { $0 as? String }.filter { !$0.isEmpty } }
    func objects(_ k: String) -> [JSON] { ((raw[k] as? [Any]) ?? []).compactMap { $0 as? [String: Any] }.map(JSON.init) }
}
