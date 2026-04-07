# VocalFlow — Balance Display (Deepgram & Groq)

This README explains how the app displays account balances for Deepgram and Groq, how to set it up, and where to find it in the UI.

## What it does
- Shows your current balances for Deepgram and Groq inside the app’s Settings.
- Provides a manual refresh button, a loading indicator during fetch, and clear error messages.
- Displays the last updated time after a successful refresh.

## Where to find it
- Open the app’s Settings.
- Go to the section labeled “Account Balance”.
- Enter your credentials (see below), then use the refresh button to fetch balances.

## Credentials required
- Deepgram
  - API Key (required)
  - Project ID (required)
- Groq
  - API Key (required)

You can save these values in the Settings view:
- “ASR API Key” section for the Deepgram API Key.
- “Account Balance” section for the Deepgram Project ID.
- Groq section for the Groq API Key.

## How it works (high level)
- The Settings screen hosts a dedicated balance component that reads your saved credentials.
- When you tap Refresh, the app:
  1. Validates that the required credentials are present (Deepgram: API Key + Project ID; Groq: API Key).
  2. Calls a shared balance service to fetch balances from both providers.
  3. Updates the UI with either the results, an error message, or a helpful prompt if credentials are missing.
- Deepgram may return multiple balances; Groq typically returns a single balance.

## User experience details
- The Refresh button is disabled while a fetch is in progress.
- Errors are shown inline with a short explanation.
- A subtle “Updated” timestamp appears after a successful refresh.

## Troubleshooting
- Deepgram balance not showing:
  - Ensure both the Deepgram API Key and Project ID are set.
- Groq balance not showing:
  - Ensure the Groq API Key is set.
- Seeing an error when refreshing:
  - Double-check the credentials and try again.

## Privacy and security
- API keys are stored securely using the app’s keychain integration where applicable.
- Avoid committing real API keys to source control. Use the Settings screen to enter credentials at runtime.

## Files involved (for reference)
- SettingsView: Hosts the “Account Balance” section and fields for credentials.
- BalanceView: Displays balances, refresh state, and errors.
- BalanceService and BalanceInfo models: Handle fetching and representing balance data.

That’s it! With your credentials set, use the Refresh button in the Account Balance section to see your latest Deepgram and Groq balances.
