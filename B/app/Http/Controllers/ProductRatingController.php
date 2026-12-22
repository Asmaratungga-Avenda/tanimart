<?php

namespace App\Http\Controllers;

use App\Models\Order;
use App\Models\Product;
use App\Models\ProductRating;
use App\Models\User;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Validator;

class ProductRatingController extends Controller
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

    /**
     * Ringkasan rating dan daftar ulasan produk.
     *
     * @return array<string, mixed>
     */
    private function summary(Product $product, ?User $user): array
    {
        $ratings = $product->ratings()
            ->with('user:id,name')
            ->orderByDesc('updated_at')
            ->orderByDesc('id')
            ->get();

        $average = round((float) ($ratings->avg('rating') ?? 0), 1);
        $mine = $user ? $ratings->firstWhere('user_id', $user->id) : null;

        $format = static function (ProductRating $rating): array {
            return [
                'id' => $rating->id,
                'product_id' => $rating->product_id,
                'user_id' => $rating->user_id,
                'nama' => $rating->user?->name ?? 'Pelanggan',
                'rating' => $rating->rating,
                'ulasan' => $rating->ulasan,
                'balasan_admin' => $rating->balasan_admin,
                'dibalas_at' => $rating->dibalas_at?->toIso8601String(),
                'created_at' => $rating->created_at?->toIso8601String(),
                'updated_at' => $rating->updated_at?->toIso8601String(),
            ];
        };

        return [
            'rating_rata_rata' => $average,
            'jumlah_rating' => $ratings->count(),
            'rating_saya' => $mine ? $format($mine) : null,
            'ulasan' => $ratings->map($format)->values()->all(),
        ];
    }

    public function index(Request $request, $id)
    {
        $product = Product::find($id);
        if (! $product) {
            return $this->jsonResponse('gagal', 404, 'Produk tidak ditemukan');
        }

        return $this->jsonResponse(
            'sukses',
            200,
            'Rating produk berhasil diambil',
            $this->summary($product, $request->user('sanctum'))
        );
    }

    public function reply(Request $request, $id, $ratingId)
    {
        $product = Product::find($id);
        if (! $product) {
            return $this->jsonResponse('gagal', 404, 'Produk tidak ditemukan');
        }

        $rating = $product->ratings()->find($ratingId);
        if (! $rating) {
            return $this->jsonResponse('gagal', 404, 'Ulasan tidak ditemukan');
        }

        $validator = Validator::make($request->all(), [
            'balasan_admin' => 'required|string|max:1000',
        ]);

        if ($validator->fails()) {
            return $this->jsonResponse(
                'gagal',
                422,
                'Validasi gagal',
                null,
                $validator->errors()
            );
        }

        $reply = trim((string) $validator->validated()['balasan_admin']);
        if ($reply === '') {
            return $this->jsonResponse(
                'gagal',
                422,
                'Validasi gagal',
                null,
                ['balasan_admin' => ['Balasan admin wajib diisi.']]
            );
        }

        $rating->forceFill([
            'balasan_admin' => $reply,
            'dibalas_at' => now(),
            'dibalas_oleh' => $request->user()?->id,
        ])->save();

        return $this->jsonResponse(
            'sukses',
            200,
            'Balasan ulasan berhasil disimpan',
            $this->summary($product, null)
        );
    }

    public function store(Request $request, $id)
    {
        $product = Product::find($id);
        if (! $product) {
            return $this->jsonResponse('gagal', 404, 'Produk tidak ditemukan');
        }

        $validator = Validator::make($request->all(), [
            'rating' => 'required|integer|min:1|max:5',
            'ulasan' => 'nullable|string|max:1000',
        ]);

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
        $ulasan = isset($validated['ulasan']) ? trim((string) $validated['ulasan']) : '';
        $user = $request->user();

        $hasCompletedOrder = Order::where('customer_id', $user->id)
            ->where('status', 'selesai')
            ->whereHas('items', function ($query) use ($product) {
                $query->where('product_id', $product->id);
            })
            ->exists();

        if (! $hasCompletedOrder) {
            return $this->jsonResponse(
                'gagal',
                403,
                'Rating hanya dapat diberikan setelah pesanan selesai dikirim.'
            );
        }

        $rating = ProductRating::updateOrCreate(
            [
                'product_id' => $product->id,
                'user_id' => $user->id,
            ],
            [
                'rating' => (int) $validated['rating'],
                'ulasan' => $ulasan === '' ? null : $ulasan,
            ]
        );

        $created = $rating->wasRecentlyCreated;

        return $this->jsonResponse(
            'sukses',
            $created ? 201 : 200,
            $created ? 'Rating berhasil ditambahkan' : 'Rating berhasil diperbarui',
            $this->summary($product, $user)
        );
    }
}
