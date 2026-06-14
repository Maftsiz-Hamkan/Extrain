//
//  SupabaseConfig.swift
//  Extrain
//
//  Reads Supabase credentials from Info.plist, which are themselves populated
//  from Secrets.xcconfig build settings via $(SUPABASE_URL) substitution.
//
//  NOTE on xcconfig: `//` starts a comment, so the URL must be escaped in the
//  xcconfig as  https:/$()/your-project.supabase.co  (the empty $() breaks the
//  `//` token without changing the resulting string).
//

import Foundation

enum SupabaseConfig {

    /// The OAuth redirect deep link handled in `ExtrainApp.onOpenURL`.
    static let redirectURL = URL(string: "wass.extrain://auth-callback")!

    static var url: URL? {
        guard let raw = infoValue(for: "SUPABASE_URL"), isReal(raw) else { return nil }
        return URL(string: raw)
    }

    static var anonKey: String? {
        guard let raw = infoValue(for: "SUPABASE_ANON_KEY"), isReal(raw) else { return nil }
        return raw
    }

    /// True only when both a valid URL and key are present.
    static var isConfigured: Bool {
        url != nil && anonKey != nil
    }

    // MARK: - Private

    private static func infoValue(for key: String) -> String? {
        guard let value = Bundle.main.object(forInfoDictionaryKey: key) as? String else { return nil }
        return value.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Rejects empty strings and the placeholder values shipped in the example config.
    private static func isReal(_ value: String) -> Bool {
        guard !value.isEmpty else { return false }
        let placeholders = [
            "your-project.supabase.co",
            "https://your-project.supabase.co",
            "your-anon-key",
            "YOUR_SUPABASE_URL",
            "YOUR_SUPABASE_ANON_KEY"
        ]
        return !placeholders.contains(value)
    }
}
