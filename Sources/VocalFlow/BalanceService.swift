import Foundation

// MARK: - Models

struct DeepgramProject: Codable {
    let project_id: String
    let name: String
}

struct DeepgramProjectsResponse: Codable {
    let projects: [DeepgramProject]
}

struct DeepgramBalance: Codable {
    let balance_id: String
    let amount: Double
    let units: String
    let purchase_order_id: String?
}

struct DeepgramBalancesResponse: Codable {
    let balances: [DeepgramBalance]
}

struct BalanceInfo {
    let provider: String
    let amount: Double
    let units: String
    let displayText: String
}

// MARK: - BalanceService

class BalanceService {
    static let shared = BalanceService()

    private let session = URLSession.shared

    // MARK: - Auto-fetch Deepgram Project ID

    /// Fetches the first project ID associated with the given API key.
    func fetchDeepgramProjectId(
        apiKey: String,
        completion: @escaping (Result<String, Error>) -> Void
    ) {
        guard !apiKey.isEmpty else {
            completion(.failure(BalanceServiceError.missingCredentials))
            return
        }

        guard let url = URL(string: "https://api.deepgram.com/v1/projects") else {
            completion(.failure(BalanceServiceError.invalidURL))
            return
        }

        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.setValue("Token \(apiKey)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        session.dataTask(with: request) { data, response, error in
            if let error = error {
                completion(.failure(error))
                return
            }

            guard let data = data else {
                completion(.failure(BalanceServiceError.noData))
                return
            }

            if let httpResponse = response as? HTTPURLResponse, httpResponse.statusCode != 200 {
                completion(.failure(BalanceServiceError.networkError("HTTP \(httpResponse.statusCode)")))
                return
            }

            do {
                let decoded = try JSONDecoder().decode(DeepgramProjectsResponse.self, from: data)
                guard let firstProject = decoded.projects.first else {
                    completion(.failure(BalanceServiceError.networkError("No projects found for this API key")))
                    return
                }
                completion(.success(firstProject.project_id))
            } catch {
                completion(.failure(BalanceServiceError.decodingFailed(error)))
            }
        }.resume()
    }

    // MARK: - Deepgram Balance Fetching

    func fetchDeepgramBalance(
        apiKey: String,
        projectId: String,
        completion: @escaping (Result<[BalanceInfo], Error>) -> Void
    ) {
        guard !apiKey.isEmpty, !projectId.isEmpty else {
            completion(.failure(BalanceServiceError.missingCredentials))
            return
        }

        let urlString = "https://api.deepgram.com/v1/projects/\(projectId)/balances"
        guard let url = URL(string: urlString) else {
            completion(.failure(BalanceServiceError.invalidURL))
            return
        }

        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.setValue("Token \(apiKey)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        session.dataTask(with: request) { data, response, error in
            if let error = error { completion(.failure(error)); return }

            guard let data = data else {
                completion(.failure(BalanceServiceError.noData))
                return
            }

            if let httpResponse = response as? HTTPURLResponse, httpResponse.statusCode != 200 {
                completion(.failure(BalanceServiceError.networkError("HTTP \(httpResponse.statusCode)")))
                return
            }

            do {
                let decoded = try JSONDecoder().decode(DeepgramBalancesResponse.self, from: data)
                let balanceInfos = decoded.balances.map { balance in
                    BalanceInfo(
                        provider: "Deepgram",
                        amount: balance.amount,
                        units: balance.units,
                        displayText: self.formatDeepgramBalance(balance)
                    )
                }
                completion(.success(balanceInfos))
            } catch {
                completion(.failure(BalanceServiceError.decodingFailed(error)))
            }
        }.resume()
    }

    // MARK: - Groq Balance Fetching
    //
    // Groq does not expose a public balance/billing endpoint.
    // This method always resolves successfully with nil so callers
    // can show a graceful "Not available" message instead of an error.

    func fetchGroqBalance(
        apiKey: String,
        completion: @escaping (Result<BalanceInfo?, Error>) -> Void
    ) {
        // Groq has no public balance API — resolve immediately with nil.
        completion(.success(nil))
    }

    // MARK: - Batch Fetch
    //
    // Deepgram project ID is resolved automatically when not already stored.
    // Groq balance errors are treated as non-fatal (resolves to nil).

    func fetchAllBalances(
        deepgramApiKey: String,
        deepgramProjectId: String,         // may be empty — will be auto-fetched
        groqApiKey: String,
        completion: @escaping (Result<AllBalances, Error>) -> Void
    ) {
        // Step 1: Resolve project ID (use stored value or fetch it)
        resolveProjectId(apiKey: deepgramApiKey, stored: deepgramProjectId) { idResult in
            switch idResult {
            case .failure(let error):
                completion(.failure(error))
                return

            case .success(let resolvedId):
                // Step 2: Fetch Deepgram balance with the resolved project ID
                self.fetchDeepgramBalance(apiKey: deepgramApiKey, projectId: resolvedId) { dgResult in
                    switch dgResult {
                    case .failure(let error):
                        completion(.failure(error))

                    case .success(let dgBalances):
                        // Step 3: Groq is always non-fatal
                        self.fetchGroqBalance(apiKey: groqApiKey) { groqResult in
                            let groqBalance = try? groqResult.get()
                            let all = AllBalances(
                                resolvedProjectId: resolvedId,
                                deepgramBalances: dgBalances,
                                groqBalance: groqBalance ?? nil
                            )
                            completion(.success(all))
                        }
                    }
                }
            }
        }
    }

    // MARK: - Internals

    private func resolveProjectId(
        apiKey: String,
        stored: String,
        completion: @escaping (Result<String, Error>) -> Void
    ) {
        if !stored.isEmpty {
            completion(.success(stored))
        } else {
            fetchDeepgramProjectId(apiKey: apiKey, completion: completion)
        }
    }

    private func formatDeepgramBalance(_ balance: DeepgramBalance) -> String {
        let amountStr = String(format: "%.4f", balance.amount)
        return "\(balance.units) \(amountStr)"
    }

    private func formatGroqBalance(_ balance: GroqBalance) -> String {
        if let remaining = balance.total_remaining {
            return "Remaining: $\(String(format: "%.2f", remaining))"
        }
        return "Balance info unavailable"
    }
}

// Kept for potential future use if Groq ever exposes the endpoint
private struct GroqBalance: Codable {
    let total_granted: Double?
    let total_used: Double?
    let total_remaining: Double?
    let org_name: String?
}

// MARK: - Supporting Types

struct AllBalances {
    var resolvedProjectId: String = ""
    var deepgramBalances: [BalanceInfo] = []
    var groqBalance: BalanceInfo? = nil
}

enum BalanceServiceError: LocalizedError {
    case missingCredentials
    case invalidURL
    case noData
    case decodingFailed(Error)
    case networkError(String)

    var errorDescription: String? {
        switch self {
        case .missingCredentials:   return "Deepgram API key is missing"
        case .invalidURL:           return "Invalid URL constructed"
        case .noData:               return "No data received from API"
        case .decodingFailed(let e):return "Failed to decode response: \(e.localizedDescription)"
        case .networkError(let msg):return "Network error: \(msg)"
        }
    }
}
