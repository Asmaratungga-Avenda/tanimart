<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\UserAddress;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class AddressController extends Controller
{
    public function index(Request $request): JsonResponse
    {
        $addresses = UserAddress::query()
            ->where('user_id', $request->user()->id)
            ->latest('id')
            ->get();

        return response()->json([
            'status' => 'sukses',
            'data' => $addresses,
        ]);
    }

    public function store(Request $request): JsonResponse
    {
        $validated = $request->validate([
            'label' => ['required', 'string', 'max:60'],
            'alamat' => ['required', 'string', 'max:500'],
            'latitude' => ['required', 'numeric', 'between:-90,90'],
            'longitude' => ['required', 'numeric', 'between:-180,180'],
            'village' => ['nullable', 'string', 'max:120'],
            'district' => ['nullable', 'string', 'max:120'],
            'city' => ['nullable', 'string', 'max:120'],
            'province' => ['nullable', 'string', 'max:120'],
            'postal_code' => ['nullable', 'string', 'max:12'],
            'destination_id' => ['nullable', 'integer', 'min:1'],
            'destination_label' => ['nullable', 'string', 'max:191'],
        ]);

        $userId = $request->user()->id;
        $existing = UserAddress::query()
            ->where('user_id', $userId)
            ->whereRaw('LOWER(TRIM(label)) = ?', [mb_strtolower(trim($validated['label']))])
            ->whereRaw('LOWER(TRIM(alamat)) = ?', [mb_strtolower(trim($validated['alamat']))])
            ->first();

        if ($existing) {
            $existing->update($validated);

            return response()->json([
                'status' => 'sukses',
                'message' => 'Alamat sudah ada dan diperbarui.',
                'data' => $existing->fresh(),
            ], 200);
        }

        $address = UserAddress::create([
            'user_id' => $userId,
            ...$validated,
        ]);

        return response()->json([
            'status' => 'sukses',
            'message' => 'Alamat berhasil disimpan.',
            'data' => $address,
        ], 201);
    }

    public function update(Request $request, int $id): JsonResponse
    {
        $address = UserAddress::query()
            ->where('user_id', $request->user()->id)
            ->findOrFail($id);

        $validated = $request->validate([
            'label' => ['required', 'string', 'max:60'],
            'alamat' => ['required', 'string', 'max:500'],
            'latitude' => ['required', 'numeric', 'between:-90,90'],
            'longitude' => ['required', 'numeric', 'between:-180,180'],
            'village' => ['nullable', 'string', 'max:120'],
            'district' => ['nullable', 'string', 'max:120'],
            'city' => ['nullable', 'string', 'max:120'],
            'province' => ['nullable', 'string', 'max:120'],
            'postal_code' => ['nullable', 'string', 'max:12'],
            'destination_id' => ['nullable', 'integer', 'min:1'],
            'destination_label' => ['nullable', 'string', 'max:191'],
        ]);

        $address->update($validated);

        return response()->json([
            'status' => 'sukses',
            'message' => 'Alamat berhasil diperbarui.',
            'data' => $address->fresh(),
        ]);
    }

    public function destroy(Request $request, int $id): JsonResponse
    {
        $address = UserAddress::query()
            ->where('user_id', $request->user()->id)
            ->findOrFail($id);

        $address->delete();

        return response()->json([
            'status' => 'sukses',
            'message' => 'Alamat berhasil dihapus.',
        ]);
    }
}
