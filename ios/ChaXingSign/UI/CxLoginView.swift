import SwiftUI
import WebKit

struct CxLoginView: View {
    @EnvironmentObject private var state: AppState
    @Environment(\.dismiss) private var dismiss
    @State private var loading = true
    @State private var currentURL = ""
    @State private var message = ""

    private let loginURL = URL(string: "https://passport2.chaoxing.com/login?fid=&newversion=true&refer=https%3A%2F%2Fi.mooc.chaoxing.com")!

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button("取消") { dismiss() }
                    .font(.system(size: 13))
                    .foregroundColor(.appSub)
                Spacer()
                Text("绑定学习通")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(.appText)
                Spacer()
                Button("完成") { finish() }
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(.appAccent2)
            }
            .padding(.horizontal, 16)
            .frame(height: 52)
            .background(Color.appBG)

            if !message.isEmpty {
                Text(message)
                    .font(.system(size: 11))
                    .foregroundColor(.appFail)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 16)
                    .padding(.bottom, 6)
                    .background(Color.appBG)
            }

            ZStack(alignment: .top) {
                CxWebView(url: loginURL, loading: $loading, currentURL: $currentURL)
                if loading {
                    ProgressView()
                        .tint(.appAccent2)
                        .padding(.top, 12)
                }
            }
        }
        .background(Color.appBG.ignoresSafeArea())
    }

    private func finish() {
        WKWebsiteDataStore.default().httpCookieStore.getAllCookies { cookies in
            var map: [String: String] = [:]
            for cookie in cookies where cookie.domain.contains("chaoxing.com") {
                map[cookie.name] = cookie.value
            }
            guard let uid = map["_uid"], !uid.isEmpty else {
                Task { @MainActor in
                    message = "还没检测到登录态，请先在页面里完成学习通登录"
                }
                return
            }
            let cookieText = map.map { "\($0.key)=\($0.value)" }.joined(separator: "; ")
            let rawName = map["_name"] ?? ""
            let decoded = rawName
                .replacingOccurrences(of: "+", with: " ")
                .removingPercentEncoding ?? rawName
            let account = CxAccount(
                cookie: cookieText,
                uid: uid,
                fid: map["fid"] ?? "",
                name: decoded,
                phone: ""
            )
            Task { @MainActor in
                state.addAccount(account)
                state.showToast("学习通账号已绑定")
                dismiss()
            }
        }
    }
}

struct CxWebView: UIViewRepresentable {
    let url: URL
    @Binding var loading: Bool
    @Binding var currentURL: String

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .default()
        let webView = WKWebView(frame: .zero, configuration: config)
        webView.navigationDelegate = context.coordinator
        webView.allowsBackForwardNavigationGestures = false
        webView.customUserAgent = "Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Mobile/15E148 Safari/604.1"
        webView.load(URLRequest(url: url))
        return webView
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {}

    final class Coordinator: NSObject, WKNavigationDelegate {
        private var parent: CxWebView

        init(_ parent: CxWebView) {
            self.parent = parent
        }

        func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
            Task { @MainActor in self.parent.loading = true }
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            let url = webView.url?.absoluteString ?? ""
            Task { @MainActor in
                self.parent.loading = false
                self.parent.currentURL = url
            }
        }

        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
            Task { @MainActor in self.parent.loading = false }
        }

        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
            Task { @MainActor in self.parent.loading = false }
        }
    }
}
