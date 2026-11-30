<?php

namespace App\Shared\Database;

use Illuminate\Database\QueryException;
use Throwable;

/**
 * Cơ chế thử lại (Retry) khi Microsoft SQL Server trả về mã lỗi đồng thời tạm thời:
 *   - 1205: Deadlock Victim (Transaction was deadlocked on lock resources)
 *   - 1222: Lock Request Time Out Period Exceeded
 */
final class SqlServerRetry
{
    private const RETRYABLE_ERROR_CODES = [1205, 1222];

    /**
     * Thực thi callback với tối đa $maxAttempts lần thử khi gặp lỗi 1205/1222.
     *
     * @template T
     * @param callable(): T $callback
     * @param int $maxAttempts
     * @param int $baseDelayMs
     * @return T
     */
    public static function run(callable $callback, int $maxAttempts = 3, int $baseDelayMs = 50): mixed
    {
        $attempt = 0;

        while (true) {
            $attempt++;

            try {
                return $callback();
            } catch (Throwable $e) {
                if ($attempt >= $maxAttempts || !self::isRetryableSqlServerError($e)) {
                    throw $e;
                }

                // Backoff ngắn giúp giải tỏa tranh chấp khóa trước khi thử lại
                usleep($baseDelayMs * $attempt * 1000);
            }
        }
    }

    public static function isRetryableSqlServerError(Throwable $e): bool
    {
        $errorCode = self::extractSqlServerErrorNumber($e);
        if ($errorCode !== null && in_array($errorCode, self::RETRYABLE_ERROR_CODES, true)) {
            return true;
        }

        $message = $e->getMessage();

        return str_contains($message, '1205')
            || str_contains($message, '1222')
            || stripos($message, 'deadlock') !== false;
    }

    public static function extractSqlServerErrorNumber(Throwable $e): ?int
    {
        if ($e instanceof QueryException && is_array($e->errorInfo) && isset($e->errorInfo[1])) {
            return (int) $e->errorInfo[1];
        }

        if (is_numeric($e->getCode()) && (int) $e->getCode() > 0) {
            return (int) $e->getCode();
        }

        return null;
    }
}
