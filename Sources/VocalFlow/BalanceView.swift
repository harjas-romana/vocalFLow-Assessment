import SwiftUI

struct BalanceView: View {
    @ObservedObject var appState: AppState
    @State private var deepgramBalances: [BalanceInfo] = []
    @State private var groqBalance: BalanceInfo? = nil
    @State private var isLoading = false
    @State private var errorMessage: String? = nil
    @State private var lastRefreshTime: Date? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Account Balances")
                    .font(.headline)
                Spacer()
                Button(action: refreshBalances) {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 12))
                        .foregroundColor(.blue)
                }
                .disabled(isLoading)
                .help("Refresh balances")
            }

            Divider()

            if isLoading {
                HStack(spacing: 8) {
                    ProgressView().scaleEffect(0.8, anchor: .center)
                    Text("Fetching balances…")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)

            } else if let errorMessage = errorMessage {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        Image(systemName: "exclamationmark.circle.fill")
                            .foregroundColor(.red)
                        Text("Error fetching balances")
                            .font(.caption)
                            .fontWeight(.semibold)
                    }
                    Text(errorMessage)
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }
                .padding(.vertical, 8)

            } else {
                VStack(alignment: .leading, spacing: 10) {
                    BalanceItemView(
                        provider: "Deepgram",
                        balances: deepgramBalances,
                        color: .blue
                    )

                    Divider()

                    // Groq has no public balance API — show a friendly note
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(spacing: 6) {
                            Circle().fill(Color.orange).frame(width: 8, height: 8)
                            Text("Groq")
                                .font(.subheadline)
                                .fontWeight(.semibold)
                        }
                        Text("Balance not available via API")
                            .font(.caption)
                            .foregroundColor(.secondary)
                        Link("View usage in Groq Console →",
                             destination: URL(string: "https://console.groq.com/settings/billing")!)
                            .font(.caption)
                    }

                    if let lastRefresh = lastRefreshTime {
                        Divider()
                        Text("Updated: \(lastRefresh.formatted(date: .omitted, time: .shortened))")
                            .font(.caption2)
                            .foregroundColor(.secondary)
                    }
                }
            }
        }
        .padding()
        .background(Color(.controlBackgroundColor))
        .cornerRadius(6)
    }

    private func refreshBalances() {
        guard !appState.deepgramAPIKey.isEmpty else {
            errorMessage = "Save your Deepgram API key first."
            return
        }

        isLoading = true
        errorMessage = nil

        // Project ID is resolved automatically inside BalanceService if empty
        BalanceService.shared.fetchAllBalances(
            deepgramApiKey: appState.deepgramAPIKey,
            deepgramProjectId: appState.deepgramProjectId,
            groqApiKey: appState.groqAPIKey
        ) { result in
            DispatchQueue.main.async {
                isLoading = false
                lastRefreshTime = Date()

                switch result {
                case .success(let balances):
                    self.deepgramBalances = balances.deepgramBalances
                    self.groqBalance = balances.groqBalance
                    self.errorMessage = nil
                    // Cache the auto-resolved project ID so we don't re-fetch next time
                    if !balances.resolvedProjectId.isEmpty {
                        appState.deepgramProjectId = balances.resolvedProjectId
                    }

                case .failure(let error):
                    self.errorMessage = error.localizedDescription
                    self.deepgramBalances = []
                    self.groqBalance = nil
                }
            }
        }
    }
}

// MARK: - Balance Item View

struct BalanceItemView: View {
    let provider: String
    var balances: [BalanceInfo]? = nil
    var balance: BalanceInfo? = nil
    let color: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Circle().fill(color).frame(width: 8, height: 8)
                Text(provider)
                    .font(.subheadline)
                    .fontWeight(.semibold)
                Spacer()
            }

            if let balances = balances, !balances.isEmpty {
                ForEach(balances.indices, id: \.self) { i in
                    BalanceRow(label: "Balance", value: balances[i].displayText)
                }
            } else if let balance = balance {
                BalanceRow(label: "Balance", value: balance.displayText)
            } else {
                Text("No balance information")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
    }
}

// MARK: - Balance Row

struct BalanceRow: View {
    let label: String
    let value: String

    var body: some View {
        HStack {
            Text(label)
                .font(.caption)
                .foregroundColor(.secondary)
            Spacer()
            Text(value)
                .font(.caption)
                .fontWeight(.semibold)
                .foregroundColor(.primary)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(Color(.controlBackgroundColor).opacity(0.5))
        .cornerRadius(3)
    }
}
