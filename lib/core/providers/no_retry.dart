/// Riverpod retry policy for ARKEN: never retry automatically.
///
/// Riverpod 3 retries failing providers with exponential backoff, which is
/// meant for flaky networks. ARKEN is local-only; its providers fail for
/// deterministic reasons (most often `VaultLockedException` after a lock),
/// so retrying would only spin timers in the background.
Duration? noRetry(int retryCount, Object error) => null;
