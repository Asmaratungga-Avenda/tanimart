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

        $address = UserAddress::create([
            'user_id' => $request->user()->id,
            ...$validated,
        ]);

        return response()->json([
            'status' => 'sukses',
            'message' => 'Alamat berhasil disimpan.',
            'data' => $address,
        ], 201);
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
