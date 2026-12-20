<?php

namespace App\Http\Controllers;

use App\Models\CustomerAddress;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Validator;

class AddressController extends Controller
{
    private function jsonResponse($status, $code, $message, $data = null, $errors = null)
    {
        $response = [
            'success' => $status === 'sukses',
            'status' => $status,
            'code' => (string) $code,
            'message' => $message,
            'data' => $data,
        ];

        if ($errors !== null) {
            $response['errors'] = $errors;
        }

        return response()->json($response, (int) $code);
    }

    private function rules(bool $partial = false): array
    {
        $required = $partial ? 'sometimes|required' : 'required';

        return [
            'label' => 'nullable|string|max:50',
            'nama_penerima' => "{$required}|string|max:255",
            'alamat' => "{$required}|string|min:10|max:2000",
            'latitude' => "{$required}|numeric|between:-90,90",
            'longitude' => "{$required}|numeric|between:-180,180",
            'accuracy' => 'nullable|numeric|min:0|max:100000',
            'village' => 'nullable|string|max:255',
            'district' => 'nullable|string|max:255',
            'city' => 'nullable|string|max:255',
            'province' => 'nullable|string|max:255',
            'postal_code' => 'nullable|string|max:10',
            'is_default' => 'sometimes|boolean',
        ];
    }

    private function findOwned(Request $request, $id): ?CustomerAddress
    {
        return CustomerAddress::where('id', $id)
            ->where('user_id', $request->user()->id)
            ->first();
    }

    public function index(Request $request)
    {
        $addresses = CustomerAddress::where('user_id', $request->user()->id)
            ->orderByDesc('is_default')
            ->orderByDesc('updated_at')
            ->orderByDesc('id')
            ->get();

        return $this->jsonResponse(
            'sukses',
            200,
            'Daftar alamat pelanggan berhasil diambil',
            $addresses
        );
    }

    public function store(Request $request)
    {
        $validator = Validator::make($request->all(), $this->rules());
        if ($validator->fails()) {
            return $this->jsonResponse(
                'gagal',
                422,
                'Validasi gagal',
                null,
                $validator->errors()
            );
        }

        $validated = $validator->validated();
        $userId = (int) $request->user()->id;
        $hasExisting = CustomerAddress::where('user_id', $userId)->exists();
        $makeDefault = ! $hasExisting || $request->boolean('is_default');
        $validated['is_default'] = $makeDefault;

        $address = DB::transaction(function () use ($validated, $userId, $makeDefault): CustomerAddress {
            if ($makeDefault) {
                CustomerAddress::where('user_id', $userId)->update(['is_default' => false]);
            }

            return CustomerAddress::create([...$validated, 'user_id' => $userId]);
        });

        return $this->jsonResponse(
            'sukses',
            201,
            'Alamat pengiriman berhasil ditambahkan',
            $address->fresh()
        );
    }

    public function update(Request $request, $id)
    {
        $address = $this->findOwned($request, $id);
        if (! $address) {
            return $this->jsonResponse('gagal', 404, 'Alamat pengiriman tidak ditemukan');
        }

        $validator = Validator::make($request->all(), $this->rules(true));
        if ($validator->fails()) {
            return $this->jsonResponse(
                'gagal',
                422,
                'Validasi gagal',
                null,
                $validator->errors()
            );
        }

        $validated = $validator->validated();
        $requestedDefault = array_key_exists('is_default', $validated)
            ? (bool) $validated['is_default']
            : $address->is_default;
        // Alamat utama tidak diturunkan langsung; pilih alamat lain sebagai utama.
        $validated['is_default'] = $requestedDefault || $address->is_default;

        DB::transaction(function () use ($address, $validated): void {
            if ($validated['is_default']) {
                CustomerAddress::where('user_id', $address->user_id)
                    ->where('id', '!=', $address->id)
                    ->update(['is_default' => false]);
            }
            $address->update($validated);
        });

        return $this->jsonResponse(
            'sukses',
            200,
            'Alamat pengiriman berhasil diperbarui',
            $address->fresh()
        );
    }

    public function setDefault(Request $request, $id)
    {
        $address = $this->findOwned($request, $id);
        if (! $address) {
            return $this->jsonResponse('gagal', 404, 'Alamat pengiriman tidak ditemukan');
        }

        DB::transaction(function () use ($address): void {
            CustomerAddress::where('user_id', $address->user_id)
                ->where('id', '!=', $address->id)
                ->update(['is_default' => false]);
            $address->update(['is_default' => true]);
        });

        return $this->jsonResponse(
            'sukses',
            200,
            'Alamat pengiriman berhasil dijadikan alamat utama',
            $address->fresh()
        );
    }

    public function destroy(Request $request, $id)
    {
        $address = $this->findOwned($request, $id);
        if (! $address) {
            return $this->jsonResponse('gagal', 404, 'Alamat pengiriman tidak ditemukan');
        }

        $wasDefault = (bool) $address->is_default;

        DB::transaction(function () use ($address, $wasDefault): void {
            $address->delete();

            if ($wasDefault) {
                $next = CustomerAddress::where('user_id', $address->user_id)
                    ->orderByDesc('updated_at')
                    ->orderByDesc('id')
                    ->first();
                if ($next) {
                    $next->update(['is_default' => true]);
                }
            }
        });

        return $this->jsonResponse(
            'sukses',
            200,
            'Alamat pengiriman berhasil dihapus'
        );
    }
}
