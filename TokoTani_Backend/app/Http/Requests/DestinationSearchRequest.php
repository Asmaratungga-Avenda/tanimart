<?php

namespace App\Http\Requests;

use Illuminate\Contracts\Validation\Validator;
use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Http\Exceptions\HttpResponseException;

class DestinationSearchRequest extends FormRequest
{
    public function authorize(): bool
    {
        return true;
    }

    /**
     * @return array<string, mixed>
     */
    public function rules(): array
    {
        return [
            'search' => 'required|string|min:3|max:100',
            'limit' => 'sometimes|integer|min:1|max:20',
            'offset' => 'sometimes|integer|min:0',
        ];
    }

    protected function failedValidation(Validator $validator): void
    {
        throw new HttpResponseException(response()->json([
            'success' => false,
            'status' => 'gagal',
            'code' => '422',
            'message' => 'Validasi gagal',
            'data' => null,
            'meta' => null,
            'errors' => $validator->errors(),
        ], 422));
    }
}
