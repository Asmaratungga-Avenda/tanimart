<?php

namespace App\Exceptions;

use RuntimeException;

class MidtransException extends RuntimeException
{
    public function __construct(
        string $message,
        public readonly ?int $providerCode = null,
        public readonly ?string $providerStatus = null,
    ) {
        parent::__construct($message);
    }
}
