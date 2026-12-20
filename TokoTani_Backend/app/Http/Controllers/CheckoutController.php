<?php

namespace App\Http\Controllers;

use App\Exceptions\RajaOngkirException;
use App\Jobs\DeliverOrderSimulation;
use App\Models\Cart;
use App\Models\Courier;
use App\Models\Order;
use App\Models\PaymentMethod;
use App\Models\Product;
use App\Services\ShippingService;
use Carbon\Carbon;
use Illuminate\Database\QueryException;
use Illuminate\Http\Exceptions\HttpResponseException;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Config;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Validator;
use Illuminate\Validation\Rule;

class CheckoutController extends Controller
{
    public function __construct(private readonly ShippingService $shipping) {}

    private function jsonResponse($status, $code, $message, $data = null, $errors = null, $meta = null)
    {
        $response = [
            'success' => $status === 'sukses',
            'status' => $status,
            'code' => (string) $code,
            'message' => $message,
            'data' => $data,
            'meta' => $meta,
        ];

        if ($errors !== null) {
            $response['errors'] = $errors;
        }

        return response()->json($response, (int) $code);
    }

    private function getCustomerId(Request $request): int
    {
        return (int) $request->user()->id;
    }

    public function couriers()
    {
        $couriers = Courier::where('aktif', true)->get();

        return $this->jsonResponse(
            'sukses',
            200,
            'Daftar kurir berhasil diambil',
            $couriers
        );
    }

    public function paymentMethods()
    {
        $methods = PaymentMethod::where('aktif', true)->get();

        return $this->jsonResponse(
            'sukses',
            200,
            'Daftar metode pembayaran berhasil diambil',
            $methods
        );
    }

    public function index()
    {
        $orders = Order::with(['items.product', 'courier', 'paymentMethod', 'latestPayment'])
            ->where('customer_id', request()->user()->id)
            ->latest()
            ->get();

        return $this->jsonResponse(
            'sukses',
            200,
            'Daftar pesanan berhasil diambil',
            $orders
        );
    }

    public function show($id)
    {
        $order = Order::with(['items.product', 'courier', 'paymentMethod', 'latestPayment', 'payments'])
            ->where('customer_id', request()->user()->id)
            ->find($id);

        if (! $order) {
            return $this->jsonResponse(
                'gagal',
                404,
                'Pesanan tidak ditemukan'
            );
        }

        return $this->jsonResponse(
            'sukses',
            200,
            'Rincian pesanan berhasil diambil',
            $order
        );
    }

    public function updateStatus(Request $request, $id)
    {
        $order = Order::with(['items.product', 'courier', 'paymentMethod'])->find($id);

        if (! $order) {
            return $this->jsonResponse(
                'gagal',
                404,
                'Pesanan tidak ditemukan'
            );
        }

        $validator = Validator::make($request->all(), [
            'status' => 'required|string|in:menunggu_pembayaran,menunggu_konfirmasi,dibayar,diproses,dikirim,tiba,selesai,dibatalkan',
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

        $nextStatus = $request->input('status');
        if (! $order->canTransitionTo($nextStatus)) {
            return $this->jsonResponse(
                'gagal',
                409,
                'Perubahan status pesanan tidak diizinkan.'
            );
        }

        $order->status = $nextStatus;
        if ($nextStatus === 'dibayar') {
            $order->payment_status = 'lunas';
        }
        if ($nextStatus === 'tiba' && $order->tiba_at === null) {
            $order->tiba_at = now();
        }
        if ($nextStatus === 'selesai' && $order->selesai_at === null) {
            $order->selesai_at = now();
        }
        $order->save();

        return $this->jsonResponse(
            'sukses',
            200,
            'Status pesanan berhasil diperbarui',
            $order->load(['items.product', 'courier', 'paymentMethod'])
        );
    }

    /**
     * POST /api/pesanan/{id}/pembayaran
     * Pelanggan Konfirmasi pembayaran. Hanya boleh dilakukan oleh pemilik pesanan
     * dan hanya ketika status masih menunggu_pembayaran.
     * Konfirmasi hanya diajukan pelanggan; verifikasi tetap dilakukan admin.
     */
    public function pembayaran(Request $request, $id)
    {
        $customerId = $this->getCustomerId($request);

        $order = Order::find($id);

        if (! $order) {
            return $this->jsonResponse('gagal', 404, 'Pesanan tidak ditemukan');
        }

        // Hanya pemilik pesanan yang boleh konfirmasi pembayaran.
        if ((int) $order->customer_id !== $customerId) {
            return $this->jsonResponse('gagal', 403, 'Anda bukan pemilik pesanan ini.');
        }

        if ($order->status !== 'menunggu_pembayaran') {
            return $this->jsonResponse(
                'gagal',
                409,
                'Pembayaran hanya dapat dikonfirmasi pada pesanan yang masih menunggu pembayaran.'
            );
        }

        if (\App\Models\PaymentTransaction::where('order_id', $order->id)->exists()) {
            return $this->jsonResponse(
                'gagal',
                409,
                'Pesanan ini menggunakan pembayaran Midtrans. Buka instruksi pembayaran untuk melanjutkan.'
            );
        }

        if (! $order->canTransitionTo('menunggu_konfirmasi')) {
            return $this->jsonResponse('gagal', 409, 'Transisi status pembayaran tidak diizinkan.');
        }

        $validator = Validator::make($request->all(), [
            'payment_method_id' => 'sometimes|required|integer|exists:payment_methods,id',
        ]);

        if ($validator->fails()) {
            return $this->jsonResponse('gagal', 422, 'Validasi gagal', null, $validator->errors());
        }

        $order->update([
            'status' => 'menunggu_konfirmasi',
            'payment_status' => 'menunggu_verifikasi',
            'payment_method_id' => $validator->validated()['payment_method_id'] ?? $order->payment_method_id,
        ]);

        return $this->jsonResponse(
            'sukses',
            200,
            'Konfirmasi pembayaran diterima dan menunggu verifikasi admin.',
            $order->load(['items.product', 'courier', 'paymentMethod'])
        );
    }

    /**
     * POST /api/pesanan/{id}/kirim
     * Admin kirim pesanan. Hanya boleh dilakukan admin dan hanya ketika status diproses.
     * Setelah dikirim, simulasi pengiriman berjalan di backend (Laravel Queue).
     */
    public function kirim(Request $request, $id)
    {
        $order = Order::find($id);

        if (! $order) {
            return $this->jsonResponse('gagal', 404, 'Pesanan tidak ditemukan');
        }

        if ($order->status !== 'diproses') {
            return $this->jsonResponse(
                'gagal',
                409,
                'Pesanan hanya dapat dikirim ketika statusnya diproses.'
            );
        }

        if (! $order->canTransitionTo('dikirim')) {
            return $this->jsonResponse('gagal', 409, 'Transisi status pesanan tidak diizinkan.');
        }

        $seconds = Config::get('delivery.seconds', 5);
        $enabled = Config::get('delivery.enabled', true);

        $order->update([
            'status' => 'dikirim',
            'dikirim_at' => now(),
        ]);

        if ($enabled) {
            DeliverOrderSimulation::dispatch($order->id)->delay(now()->addSeconds($seconds));
        }

        return $this->jsonResponse(
            'sukses',
            200,
            'Pesanan berhasil dikirim. Pengiriman akan tiba dalam simulasi.',
            $order->load(['items.product', 'courier', 'paymentMethod'])
        );
    }

    /**
     * POST /api/pesanan/{id}/selesai
     * Pelanggan menyelesaikan pesanan. Hanya boleh dilakukan oleh pemilik pesanan
     * dan hanya ketika status sudah dikirim atau tiba.
     */
    public function selesai(Request $request, $id)
    {
        $customerId = $this->getCustomerId($request);

        try {
            $order = DB::transaction(function () use ($id, $customerId) {
                $order = Order::whereKey($id)->lockForUpdate()->first();

                if (! $order) {
                    abort($this->jsonResponse('gagal', 404, 'Pesanan tidak ditemukan'));
                }

                // Hanya pemilik pesanan yang boleh menyelesaikan pesanan miliknya sendiri.
                if ((int) $order->customer_id !== $customerId) {
                    abort($this->jsonResponse('gagal', 403, 'Anda bukan pemilik pesanan ini.'));
                }

                if ($order->status === 'selesai') {
                    abort($this->jsonResponse(
                        'gagal',
                        409,
                        'Pesanan ini sudah diselesaikan sebelumnya.'
                    ));
                }

                if ($order->status === 'dibatalkan') {
                    abort($this->jsonResponse(
                        'gagal',
                        409,
                        'Pesanan yang dibatalkan tidak dapat diselesaikan.'
                    ));
                }

                if (! in_array($order->status, ['dikirim', 'tiba'], true)) {
                    abort($this->jsonResponse(
                        'gagal',
                        409,
                        'Pesanan hanya dapat diselesaikan setelah status pesanan dikirim.'
                    ));
                }

                $order->status = 'selesai';
                $order->selesai_at = now();
                if ($order->tiba_at === null) {
                    $order->tiba_at = now();
                }
                $order->save();

                return $order->load(['items.product', 'courier', 'paymentMethod']);
            });
        } catch (HttpResponseException $e) {
            return $e->getResponse();
        }

        return $this->jsonResponse(
            'sukses',
            200,
            'Pesanan selesai. Terima kasih telah berbelanja di TaniMart.',
            $order
        );
    }

    public function store(Request $request)
    {
        $customerId = $this->getCustomerId($request);

        // Mendukung kunci idempoten baik dari header maupun body JSON
        $idempotencyKey = $request->header('X-Kunci-Idempoten')
            ?: $request->header('X-Idempotency-Key')
            ?: $request->header('Idempotency-Key')
            ?: $request->input('idempotency_key');

        $idempotencyKey = is_string($idempotencyKey) && trim($idempotencyKey) !== '' ? trim($idempotencyKey) : null;

        if ($idempotencyKey) {
            $existingOrder = Order::with('items')
                ->where('idempotency_key', $idempotencyKey)
                ->first();

            if ($existingOrder) {
                if ((int) $existingOrder->customer_id !== $customerId) {
                    return $this->jsonResponse(
                        'gagal',
                        409,
                        'Kunci idempotensi tidak dapat digunakan untuk akun ini.'
                    );
                }

                return $this->jsonResponse(
                    'sukses',
                    200,
                    'Pesanan sudah diproses sebelumnya',
                    $existingOrder
                );
            }
        }

        $inputData = $request->all();
        if (! array_key_exists('items', $inputData)) {
            $inputData['items'] = Cart::where('customer_id', $customerId)
                ->get(['product_id', 'quantity'])
                ->map(fn (Cart $item) => [
                    'product_id' => $item->product_id,
                    'quantity' => $item->quantity,
                ])
                ->all();
        }
        if ($idempotencyKey !== null) {
            $inputData['idempotency_key'] = $idempotencyKey;
        }

        $validator = Validator::make($inputData, [
            'nama_penerima' => 'required|string|max:255',
            'alamat_penerima' => 'required|string|max:2000',
            'latitude' => 'nullable|required_with:longitude|numeric|between:-90,90',
            'longitude' => 'nullable|required_with:latitude|numeric|between:-180,180',
            'accuracy' => 'nullable|numeric|min:0|max:100000',
            'kurir_id' => [
                'required',
                Rule::exists('couriers', 'id')
                    ->where('aktif', true)
                    ->whereNull('deleted_at'),
            ],
            'payment_method_id' => ['required', Rule::exists('payment_methods', 'id')->where('aktif', true)],
            'items' => 'required|array|min:1',
            'items.*.product_id' => 'required|integer|distinct|exists:products,id',
            'items.*.quantity' => 'required|integer|min:1',
            'shipping' => 'nullable|array',
            'shipping.destination_id' => 'required_with:shipping|integer|min:1',
            'shipping.courier_code' => 'required_with:shipping|string|max:20',
            'shipping.service' => 'required_with:shipping|string|max:50',
            'tanggal_antar' => 'required|date_format:Y-m-d|after_or_equal:today',
            'idempotency_key' => 'nullable|string|max:255',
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
        $tanggalAntar = Carbon::createFromFormat('Y-m-d', $validated['tanggal_antar'])->startOfDay();
        $isSameDay = $tanggalAntar->isSameDay(Carbon::today());

        $shippingQuote = null;
        if (! empty($validated['shipping'])) {
            $shippingInput = $validated['shipping'];
            $shippingCourier = $this->shipping->courierForCode($shippingInput['courier_code']);

            if (! $shippingCourier || (int) $shippingCourier->id !== (int) $validated['kurir_id']) {
                return $this->jsonResponse(
                    'gagal',
                    422,
                    'Kurir pengiriman tidak cocok dengan layanan yang dipilih.',
                    null,
                    ['shipping.courier_code' => ['Kurir pengiriman tidak cocok dengan layanan yang dipilih.']]
                );
            }

            if (! $this->shipping->isConfigured()) {
                return $this->jsonResponse(
                    'gagal',
                    503,
                    'Layanan RajaOngkir belum dikonfigurasi. Hubungi administrator.'
                );
            }

            try {
                $shippingQuote = $this->shipping->findService(
                    (int) $shippingInput['destination_id'],
                    $shippingInput['courier_code'],
                    $shippingInput['service'],
                    $validated['items']
                );
            } catch (RajaOngkirException $e) {
                return $this->jsonResponse('gagal', $e->httpStatus, $e->getMessage());
            }

            if ($shippingQuote === null) {
                return $this->jsonResponse(
                    'gagal',
                    422,
                    'Layanan pengiriman yang dipilih tidak tersedia.',
                    null,
                    ['shipping.service' => ['Layanan pengiriman yang dipilih tidak tersedia.']]
                );
            }
        }

        try {
            $order = DB::transaction(function () use ($validated, $isSameDay, $idempotencyKey, $customerId, $shippingQuote) {
                $subtotal = 0;
                $orderItems = [];

                // Mengurutkan item berdasarkan product_id untuk mencegah deadlock pada transaksi bersamaan
                $items = collect($validated['items'])->sortBy('product_id')->values()->all();

                foreach ($items as $item) {
                    $product = Product::lockForUpdate()->find($item['product_id']);

                    if (! $product) {
                        abort($this->jsonResponse(
                            'gagal',
                            404,
                            'Produk tidak ditemukan'
                        ));
                    }

                    if (! $product->tersedia || $product->stok <= 0) {
                        abort($this->jsonResponse(
                            'gagal',
                            409,
                            "Produk {$product->nama} habis atau tidak tersedia"
                        ));
                    }

                    if ($item['quantity'] > $product->stok) {
                        abort($this->jsonResponse(
                            'gagal',
                            409,
                            "Stok untuk produk '{$product->nama}' tidak mencukupi"
                        ));
                    }

                    if ($product->mudah_rusak && ! $isSameDay) {
                        abort($this->jsonResponse(
                            'gagal',
                            422,
                            "Produk '{$product->nama}' wajib dikirim pada hari yang sama",
                            null,
                            ['checkout' => ["Produk '{$product->nama}' wajib dikirim pada hari yang sama"]]
                        ));
                    }

                    $maxQuantity = $product->mudah_rusak
                        ? (int) Config::get('checkout.max_mudah_rusak_per_pesanan', 5)
                        : 20;

                    if ($item['quantity'] > $maxQuantity) {
                        abort($this->jsonResponse(
                            'gagal',
                            422,
                            "Kuantitas maksimal {$maxQuantity} untuk produk '{$product->nama}'",
                            null,
                            ['checkout' => ["Kuantitas maksimal {$maxQuantity} untuk produk '{$product->nama}'"]]
                        ));
                    }

                    $hargaFinal = $product->harga_akhir;
                    $itemSubtotal = $hargaFinal * $item['quantity'];
                    $subtotal += $itemSubtotal;
                    $product->stok -= $item['quantity'];

                    if ($product->stok <= 0) {
                        $product->tersedia = false;
                    }

                    $product->save();
                    $orderItems[] = [
                        'product_id' => $product->id,
                        'nama_produk' => $product->nama,
                        'quantity' => $item['quantity'],
                        'harga_satuan' => $hargaFinal,
                        'subtotal' => $itemSubtotal,
                    ];
                }

                $kurir = Courier::where('id', $validated['kurir_id'])->where('aktif', true)->lockForUpdate()->first();
                if (! $kurir) {
                    abort($this->jsonResponse('gagal', 422, 'Kurir tidak tersedia atau tidak aktif'));
                }

                if ($kurir->isExternal()) {
                    // Kurir eksternal wajib memakai quote RajaOngkir yang sudah divalidasi.
                    if ($shippingQuote === null) {
                        abort($this->jsonResponse(
                            'gagal',
                            422,
                            'Kurir ini menggunakan tarif RajaOngkir. Pilih layanan pengiriman terlebih dahulu.',
                            null,
                            ['shipping' => ['Layanan pengiriman wajib dipilih untuk kurir ini.']]
                        ));
                    }

                    $ongkir = (int) $shippingQuote['cost'];
                } else {
                    $ongkir = (int) $kurir->tarif;
                }

                $order = Order::create([
                    'customer_id' => $customerId,
                    'pelanggan_id' => $customerId,
                    'nama_penerima' => $validated['nama_penerima'],
                    'alamat_penerima' => $validated['alamat_penerima'],
                    'latitude' => $validated['latitude'] ?? null,
                    'longitude' => $validated['longitude'] ?? null,
                    'accuracy' => $validated['accuracy'] ?? null,
                    'kurir_id' => $validated['kurir_id'],
                    'payment_method_id' => $validated['payment_method_id'],
                    'subtotal' => $subtotal,
                    'ongkir' => $ongkir,
                    'total_harga' => $subtotal + $ongkir,
                    'status' => 'menunggu_pembayaran',
                    'payment_status' => 'belum_bayar',
                    'idempotency_key' => $idempotencyKey,
                    'tanggal_antar' => $validated['tanggal_antar'],
                    'tanggal_pengantaran' => $validated['tanggal_antar'],
                    'slot_pengantaran' => $validated['slot_pengantaran'] ?? null,
                ]);

                $order->items()->createMany($orderItems);

                // Sinkronisasi keranjang: Hapus item yang berhasil di-checkout dari tabel carts
                $orderedProductIds = collect($orderItems)->pluck('product_id')->all();
                Cart::where('customer_id', $customerId)
                    ->whereIn('product_id', $orderedProductIds)
                    ->delete();

                return $order->load('items');
            }, 5);

            return $this->jsonResponse(
                'sukses',
                201,
                'Checkout berhasil diproses',
                $order
            );
        } catch (HttpResponseException $e) {
            return $e->getResponse();
        } catch (QueryException $e) {
            if ($idempotencyKey) {
                $existingOrder = Order::with('items')
                    ->where('idempotency_key', $idempotencyKey)
                    ->first();

                if ($existingOrder) {
                    if ((int) $existingOrder->customer_id !== $customerId) {
                        return $this->jsonResponse(
                            'gagal',
                            409,
                            'Kunci idempotensi tidak dapat digunakan untuk akun ini.'
                        );
                    }

                    return $this->jsonResponse(
                        'sukses',
                        200,
                        'Pesanan sudah diproses sebelumnya',
                        $existingOrder
                    );
                }
            }

            report($e);

            return $this->jsonResponse(
                'gagal',
                500,
                'Terjadi kesalahan pada server'
            );
        } catch (\Throwable $e) {
            report($e);

            return $this->jsonResponse(
                'gagal',
                500,
                'Terjadi kesalahan pada server'
            );
        }
    }

    public function updateOrder(Request $request, $id)
    {
        $customerId = $this->getCustomerId($request);

        $validator = Validator::make($request->all(), [
            'items' => 'required|array|min:1',
            'items.*.product_id' => 'required|integer|distinct|exists:products,id',
            'items.*.quantity' => 'required|integer|min:1',
        ]);

        if ($validator->fails()) {
            return $this->jsonResponse('gagal', 422, 'Data perubahan pesanan tidak valid', null, $validator->errors());
        }

        $validated = $validator->validated();

        try {
            $updated = DB::transaction(function () use ($id, $customerId, $validated) {
                $order = Order::with('items')
                    ->where('customer_id', $customerId)
                    ->lockForUpdate()
                    ->find($id);

                if (! $order) {
                    throw new HttpResponseException(
                        $this->jsonResponse('gagal', 404, 'Pesanan tidak ditemukan')
                    );
                }

                if ($order->status !== 'menunggu_pembayaran' || $order->payment_status === 'lunas') {
                    throw new HttpResponseException(
                        $this->jsonResponse('gagal', 422, 'Pesanan yang sudah dibayar atau diproses tidak dapat diubah')
                    );
                }

                if (\App\Models\PaymentTransaction::where('order_id', $order->id)->exists()) {
                    throw new HttpResponseException(
                        $this->jsonResponse(
                            'gagal',
                            409,
                            'Pesanan yang sudah memiliki transaksi pembayaran Midtrans tidak dapat diubah.'
                        )
                    );
                }

                // Kembalikan stok item lama secara terkunci agar flag tersedia ikut pulih.
                $oldItems = $order->items->sortBy('product_id')->values();
                foreach ($oldItems as $oldItem) {
                    $oldProduct = Product::lockForUpdate()->find($oldItem->product_id);
                    if ($oldProduct) {
                        $oldProduct->stok += (int) $oldItem->quantity;
                        if ($oldProduct->stok > 0 && ! $oldProduct->tersedia) {
                            $oldProduct->tersedia = true;
                        }
                        $oldProduct->save();
                    }
                }
                $order->items()->delete();

                $tanggalAntar = $order->tanggal_antar
                    ? Carbon::parse($order->tanggal_antar)->startOfDay()
                    : null;
                $isSameDay = $tanggalAntar ? $tanggalAntar->isSameDay(Carbon::today()) : false;

                // Urutkan berdasarkan product_id untuk mencegah deadlock.
                $incomingItems = collect($validated['items'])->sortBy('product_id')->values()->all();

                $newItems = [];
                $subtotal = 0;
                foreach ($incomingItems as $item) {
                    $product = Product::lockForUpdate()->findOrFail($item['product_id']);
                    if (! $product->tersedia || $product->stok < $item['quantity']) {
                        throw new HttpResponseException(
                            $this->jsonResponse('gagal', 422, "Stok {$product->nama} tidak mencukupi")
                        );
                    }
                    if ($product->mudah_rusak && ! $isSameDay) {
                        throw new HttpResponseException(
                            $this->jsonResponse('gagal', 422, "Produk '{$product->nama}' wajib dikirim pada hari yang sama")
                        );
                    }
                    $maxQuantity = $product->mudah_rusak
                        ? (int) Config::get('checkout.max_mudah_rusak_per_pesanan', 5)
                        : 20;
                    if ($item['quantity'] > $maxQuantity) {
                        throw new HttpResponseException(
                            $this->jsonResponse('gagal', 422, "Kuantitas maksimal {$maxQuantity} untuk produk '{$product->nama}'")
                        );
                    }

                    $product->stok -= (int) $item['quantity'];
                    if ($product->stok <= 0) {
                        $product->tersedia = false;
                    }
                    $product->save();

                    $hargaFinal = $product->harga_akhir;
                    $itemSubtotal = $hargaFinal * $item['quantity'];
                    $subtotal += $itemSubtotal;
                    $newItems[] = [
                        'product_id' => $product->id,
                        'nama_produk' => $product->nama,
                        'quantity' => $item['quantity'],
                        'harga_satuan' => $hargaFinal,
                        'subtotal' => $itemSubtotal,
                    ];
                }

                $order->items()->createMany($newItems);
                $order->update([
                    'subtotal' => $subtotal,
                    'total_harga' => $subtotal + (int) $order->ongkir,
                ]);

                return $order->load(['items.product', 'courier', 'paymentMethod']);
            });
        } catch (HttpResponseException $e) {
            return $e->getResponse();
        }

        return $this->jsonResponse('sukses', 200, 'Pesanan berhasil diperbarui', $updated);
    }

    public function requestCancellation(Request $request, $id)
    {
        $order = Order::where('customer_id', $request->user()->id)->find($id);
        if (! $order) {
            return $this->jsonResponse('gagal', 404, 'Pesanan tidak ditemukan');
        }
        if (in_array($order->status, ['dikirim', 'tiba', 'selesai', 'dibatalkan', 'pending_cancellation'], true)) {
            return $this->jsonResponse('gagal', 422, 'Pesanan tidak dapat diajukan pembatalan');
        }

        $reason = trim((string) $request->input('reason', ''));
        if ($reason === '') {
            return $this->jsonResponse('gagal', 422, 'Alasan pembatalan wajib diisi');
        }

        $history = is_array($order->cancellation_history) ? $order->cancellation_history : [];
        $history[] = [
            'by' => 'user',
            'action' => 'requested',
            'reason' => $reason,
            'previous_status' => $order->status,
            'at' => now()->toIso8601String(),
        ];

        $order->update([
            'status' => 'pending_cancellation',
            'cancellation_reason' => $reason,
            'cancellation_requested_at' => now(),
            'cancellation_admin_approved_at' => null,
            'cancellation_history' => $history,
        ]);

        return $this->jsonResponse('sukses', 200, 'Permintaan pembatalan dikirim dan menunggu persetujuan admin', $order);
    }

    public function adminApproveCancellation(Request $request, $id)
    {
        $order = Order::with('items')->find($id);
        if (! $order || $order->status !== 'pending_cancellation') {
            return $this->jsonResponse('gagal', 422, 'Pesanan tidak sedang menunggu pembatalan');
        }
        if ($order->cancellation_admin_approved_at !== null) {
            return $this->jsonResponse('gagal', 409, 'Permintaan pembatalan sudah disetujui sebelumnya.');
        }

        $history = is_array($order->cancellation_history) ? $order->cancellation_history : [];
        $history[] = ['by' => 'admin', 'action' => 'approved', 'at' => now()->toIso8601String()];

        $order->update([
            'cancellation_admin_approved_at' => now(),
            'cancellation_history' => $history,
        ]);

        return $this->jsonResponse('sukses', 200, 'Admin menyetujui pembatalan. Menunggu konfirmasi pengguna.', $order);
    }

    public function confirmCancellation(Request $request, $id)
    {
        $customerId = $this->getCustomerId($request);

        try {
            $order = DB::transaction(function () use ($id, $customerId) {
                $order = Order::with('items')
                    ->where('customer_id', $customerId)
                    ->lockForUpdate()
                    ->find($id);

                if (! $order || $order->status !== 'pending_cancellation') {
                    throw new HttpResponseException(
                        $this->jsonResponse('gagal', 422, 'Pesanan tidak sedang menunggu pembatalan')
                    );
                }
                if (! $order->cancellation_admin_approved_at) {
                    throw new HttpResponseException(
                        $this->jsonResponse('gagal', 422, 'Menunggu persetujuan admin terlebih dahulu')
                    );
                }

                $history = is_array($order->cancellation_history) ? $order->cancellation_history : [];
                $history[] = ['by' => 'user', 'action' => 'confirmed', 'at' => now()->toIso8601String()];

                // Pengembalian stok dilakukan sekali oleh event Order::updating() saat status berubah ke 'dibatalkan'.
                $order->update([
                    'status' => 'dibatalkan',
                    'cancellation_user_confirmed_at' => now(),
                    'cancellation_history' => $history,
                ]);

                return $order->fresh();
            });
        } catch (HttpResponseException $e) {
            return $e->getResponse();
        }

        return $this->jsonResponse('sukses', 200, 'Pesanan resmi dibatalkan', $order);
    }

    public function rejectCancellation(Request $request, $id)
    {
        $user = $request->user();
        $isAdmin = $user->role === 'admin';

        try {
            $order = DB::transaction(function () use ($id, $user, $isAdmin, $request) {
                $query = Order::lockForUpdate();
                if (! $isAdmin) {
                    $query->where('customer_id', $user->id);
                }
                $order = $query->find($id);

                if (! $order) {
                    throw new HttpResponseException(
                        $this->jsonResponse('gagal', 404, 'Pesanan tidak ditemukan')
                    );
                }
                if ($order->status !== 'pending_cancellation') {
                    throw new HttpResponseException(
                        $this->jsonResponse('gagal', 422, 'Pesanan tidak sedang menunggu pembatalan')
                    );
                }

                $by = $isAdmin ? 'admin' : 'user';
                $reason = trim((string) $request->input('reason', 'Ditolak'));
                $history = is_array($order->cancellation_history) ? $order->cancellation_history : [];

                // Pulihkan status sebelum pengajuan pembatalan; fallback ke status aman.
                $previousStatus = $order->payment_status === 'lunas' ? 'dibayar' : 'menunggu_pembayaran';
                for ($i = count($history) - 1; $i >= 0; $i--) {
                    if (($history[$i]['action'] ?? null) === 'requested' && ! empty($history[$i]['previous_status'])) {
                        $previousStatus = (string) $history[$i]['previous_status'];
                        break;
                    }
                }

                $history[] = ['by' => $by, 'action' => 'rejected', 'reason' => $reason, 'at' => now()->toIso8601String()];

                $order->update([
                    'status' => $previousStatus,
                    'cancellation_admin_approved_at' => null,
                    'cancellation_rejected_by' => $by,
                    'cancellation_rejected_reason' => $reason,
                    'cancellation_history' => $history,
                ]);

                return $order->fresh();
            });
        } catch (HttpResponseException $e) {
            return $e->getResponse();
        }

        return $this->jsonResponse('sukses', 200, 'Permintaan pembatalan ditolak', $order);
    }

    public function destroy(Request $request, $id)
    {
        $order = Order::where('customer_id', $request->user()->id)->find($id);
        if (! $order) {
            return $this->jsonResponse('gagal', 404, 'Pesanan tidak ditemukan');
        }

        if (! in_array($order->status, ['selesai', 'dibatalkan'], true)) {
            return $this->jsonResponse('gagal', 422, 'Pesanan aktif tidak dapat dihapus');
        }

        $order->delete();

        return $this->jsonResponse('sukses', 200, 'Pesanan berhasil dihapus dari riwayat');
    }
}
