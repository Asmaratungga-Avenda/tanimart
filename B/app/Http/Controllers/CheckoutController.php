<?php

namespace App\Http\Controllers;

use App\Exceptions\RajaOngkirException;
use App\Jobs\DeliverOrderSimulation;
use App\Models\AppNotification;
use App\Models\Cart;
use App\Models\Courier;
use App\Models\Order;
use App\Models\PaymentMethod;
use App\Models\PaymentTransaction;
use App\Models\Product;
use App\Services\PaymentService;
use App\Services\DeliveryTrackingService;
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
    public function __construct(
        private readonly ShippingService $shipping,
        private readonly PaymentService $payments,
        private readonly DeliveryTrackingService $tracking,
    ) {}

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

    private function dispatchDeliverySimulation(Order $order): void
    {
        if (! Config::get('delivery.enabled', true)) {
            return;
        }

        $seconds = max(1, (int) Config::get('delivery.seconds', 5));
        DeliverOrderSimulation::dispatch($order->id)->delay(now()->addSeconds($seconds));
    }

    /**
     * Hash kanonis dari niat checkout agar kunci idempoten yang sama
     * tidak dapat dipakai ulang untuk payload berbeda.
     */
    private function checkoutRequestHash(Request $request): string
    {
        $input = $request->only([
            'nama_penerima',
            'alamat_penerima',
            'latitude',
            'longitude',
            'accuracy',
            'kurir_id',
            'payment_method_id',
            'tanggal_antar',
            'slot_pengantaran',
        ]);

        if ($request->has('items') && is_array($request->input('items'))) {
            $input['items'] = collect($request->input('items'))
                ->filter(fn ($item) => is_array($item))
                ->map(fn ($item) => [
                    'product_id' => (int) ($item['product_id'] ?? 0),
                    'quantity' => (int) ($item['quantity'] ?? 0),
                ])
                ->sortBy([['product_id', 'asc'], ['quantity', 'asc']])
                ->values()
                ->all();
        }

        if ($request->has('shipping') && is_array($request->input('shipping'))) {
            $shipping = $request->input('shipping');
            $input['shipping'] = [
                'destination_id' => $shipping['destination_id'] ?? null,
                'courier_code' => $shipping['courier_code'] ?? null,
                'service' => $shipping['service'] ?? null,
            ];
        }

        ksort($input);

        return hash('sha256', json_encode($input, JSON_UNESCAPED_SLASHES | JSON_UNESCAPED_UNICODE));
    }

    private function idempotentResponse(?Order $existingOrder, int $customerId, string $requestHash)
    {
        if ((int) $existingOrder->customer_id !== $customerId) {
            return $this->jsonResponse(
                'gagal',
                409,
                'Kunci idempotensi tidak dapat digunakan untuk akun ini.'
            );
        }

        if ($existingOrder->idempotency_request_hash !== null
            && ! hash_equals($existingOrder->idempotency_request_hash, $requestHash)) {
            return $this->jsonResponse(
                'gagal',
                409,
                'Kunci idempotensi sudah digunakan untuk permintaan yang berbeda.'
            );
        }

        return $this->jsonResponse(
            'sukses',
            200,
            'Pesanan sudah diproses sebelumnya',
            $existingOrder->load(['items.product', 'courier', 'paymentMethod'])
        );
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

    public function tracking(Request $request, int $id)
    {
        if (! Config::get('delivery.enabled', true)) {
            return $this->jsonResponse('gagal', 409, 'Simulasi tracking tidak aktif.');
        }

        $result = DB::transaction(function () use ($id, $request) {
            $order = Order::where('customer_id', $request->user()->id)
                ->lockForUpdate()
                ->find($id);

            if (! $order) {
                return ['error' => 'not_found'];
            }

            if (! in_array($order->status, ['dikirim', 'tiba', 'selesai'], true)) {
                return ['error' => 'not_active'];
            }

            if ($order->latitude === null || $order->longitude === null || $order->dikirim_at === null) {
                return ['error' => 'unavailable'];
            }

            return ['tracking' => $this->tracking->snapshot($order)];
        });

        if (($result['error'] ?? null) === 'not_found') {
            return $this->jsonResponse('gagal', 404, 'Pesanan tidak ditemukan');
        }

        if (($result['error'] ?? null) === 'not_active') {
            return $this->jsonResponse('gagal', 409, 'Tracking aktif setelah pesanan dikirim.');
        }

        if (($result['error'] ?? null) === 'unavailable') {
            return $this->jsonResponse('gagal', 409, 'Data koordinat atau waktu pengiriman tidak tersedia.');
        }

        return $this->jsonResponse(
            'sukses',
            200,
            'Informasi tracking berhasil diambil',
            $result['tracking']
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

        try {
            $order = DB::transaction(function () use ($id, $nextStatus) {
                $order = Order::with('items.product')
                    ->lockForUpdate()
                    ->findOrFail($id);

                if (! $order->canTransitionTo($nextStatus)) {
                    abort($this->jsonResponse(
                        'gagal',
                        409,
                        'Perubahan status pesanan tidak diizinkan.'
                    ));
                }

                $order->status = $nextStatus;
                if ($nextStatus === 'dibayar') {
                    $order->payment_status = 'lunas';
                }
                if ($nextStatus === 'dikirim' && $order->dikirim_at === null) {
                    $order->dikirim_at = now();
                }
                if ($nextStatus === 'tiba' && $order->tiba_at === null) {
                    $order->tiba_at = now();
                }
                if ($nextStatus === 'selesai' && $order->selesai_at === null) {
                    $order->selesai_at = now();
                }
                $order->save();

                return $order->load(['items.product', 'courier', 'paymentMethod']);
            });
        } catch (HttpResponseException $e) {
            return $e->getResponse();
        }

        if ($nextStatus === 'dikirim') {
            $this->dispatchDeliverySimulation($order);
        }

        return $this->jsonResponse(
            'sukses',
            200,
            'Status pesanan berhasil diperbarui',
            $order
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

        if (PaymentTransaction::where('order_id', $order->id)->exists()) {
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
        try {
            $order = DB::transaction(function () use ($id) {
                $order = Order::lockForUpdate()->find($id);

                if (! $order) {
                    abort($this->jsonResponse('gagal', 404, 'Pesanan tidak ditemukan'));
                }

                if ($order->status !== 'diproses') {
                    abort($this->jsonResponse(
                        'gagal',
                        409,
                        'Pesanan hanya dapat dikirim ketika statusnya diproses.'
                    ));
                }

                if (! $order->canTransitionTo('dikirim')) {
                    abort($this->jsonResponse('gagal', 409, 'Transisi status pesanan tidak diizinkan.'));
                }

                $order->status = 'dikirim';
                $order->dikirim_at = now();
                $order->save();

                return $order->load(['items.product', 'courier', 'paymentMethod']);
            });
        } catch (HttpResponseException $e) {
            return $e->getResponse();
        }

        $this->dispatchDeliverySimulation($order);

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
        $requestHash = $this->checkoutRequestHash($request);

        if ($idempotencyKey) {
            $existingOrder = Order::with('items')
                ->where('idempotency_key', $idempotencyKey)
                ->first();

            if ($existingOrder) {
                return $this->idempotentResponse($existingOrder, $customerId, $requestHash);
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
            'slot_pengantaran' => 'nullable|string|max:50',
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
            $order = DB::transaction(function () use ($validated, $isSameDay, $idempotencyKey, $requestHash, $customerId, $shippingQuote) {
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

                    $itemSubtotal = $product->harga * $item['quantity'];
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
                        'harga_satuan' => $product->harga,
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
                    'idempotency_request_hash' => $idempotencyKey ? $requestHash : null,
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
                    return $this->idempotentResponse($existingOrder, $customerId, $requestHash);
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
        $customerId = (int) $request->user()->id;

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
                $order = Order::where('customer_id', $customerId)
                    ->whereKey($id)
                    ->lockForUpdate()
                    ->first();

                if (! $order) {
                    abort($this->jsonResponse('gagal', 404, 'Pesanan tidak ditemukan'));
                }

                if ($order->status !== 'menunggu_pembayaran' || $order->payment_status === 'lunas') {
                    abort($this->jsonResponse('gagal', 422, 'Pesanan yang sudah dibayar atau diproses tidak dapat diubah'));
                }

                if (PaymentTransaction::where('order_id', $order->id)->exists()) {
                    abort($this->jsonResponse('gagal', 422, 'Pesanan dengan transaksi pembayaran tidak dapat diubah'));
                }

                $oldItems = $order->items()->get();

                // Kunci semua produk terkait dalam urutan menaik untuk mencegah deadlock.
                $productIds = collect($oldItems)
                    ->pluck('product_id')
                    ->merge(collect($validated['items'])->pluck('product_id'))
                    ->unique()
                    ->sort()
                    ->values();

                $products = Product::whereIn('id', $productIds)
                    ->orderBy('id')
                    ->lockForUpdate()
                    ->get()
                    ->keyBy('id');

                // Kembalikan stok item lama terlebih dahulu (termasuk yang produknya kini tersedia lagi).
                foreach ($oldItems as $oldItem) {
                    $product = $products->get($oldItem->product_id);
                    if (! $product) {
                        continue;
                    }
                    $product->stok += (int) $oldItem->quantity;
                    if ($product->stok > 0 && ! $product->tersedia) {
                        $product->tersedia = true;
                    }
                }

                $order->items()->delete();

                $newItems = [];
                $subtotal = 0;
                foreach (collect($validated['items'])->sortBy('product_id') as $item) {
                    $product = $products->get($item['product_id']);
                    if (! $product) {
                        abort($this->jsonResponse('gagal', 422, 'Produk tidak ditemukan'));
                    }
                    if (! $product->tersedia || $product->stok < $item['quantity']) {
                        abort($this->jsonResponse('gagal', 422, "Stok {$product->nama} tidak mencukupi"));
                    }

                    $product->stok -= (int) $item['quantity'];
                    if ($product->stok <= 0) {
                        $product->tersedia = false;
                    }

                    $itemSubtotal = $product->harga * $item['quantity'];
                    $subtotal += $itemSubtotal;
                    $newItems[] = [
                        'product_id' => $product->id,
                        'nama_produk' => $product->nama,
                        'quantity' => $item['quantity'],
                        'harga_satuan' => $product->harga,
                        'subtotal' => $itemSubtotal,
                    ];
                }

                // Simpan stok produk yang berubah.
                foreach ($products as $product) {
                    if ($product->isDirty()) {
                        $product->save();
                    }
                }

                $order->items()->createMany($newItems);
                $order->update([
                    'subtotal' => $subtotal,
                    'total_harga' => $subtotal + (int) $order->ongkir,
                ]);

                return $order->load(['items.product', 'courier', 'paymentMethod']);
            }, 5);
        } catch (HttpResponseException $e) {
            return $e->getResponse();
        }

        return $this->jsonResponse('sukses', 200, 'Pesanan berhasil diperbarui', $updated);
    }

    /**
     * Alasan pembatalan: kode alasan tetap (7 pilihan) dan deskripsi wajib
     * untuk pilihan "lainnya". Format `reason` lama tetap diterima sebagai
     * fallback kompatibilitas.
     *
     * @return array{0: ?array{code: string, label: string, other: ?string, text: string}, 1: ?array<string, list<string>>}
     */
    private function resolveCancellationReason(Request $request): array
    {
        $code = trim((string) $request->input('reason_code', ''));
        $other = trim((string) $request->input('reason_other', ''));
        $legacy = trim((string) $request->input('reason', ''));

        if ($code === '' && $legacy !== '') {
            if (array_key_exists($legacy, Order::CANCELLATION_REASONS)) {
                $code = $legacy;
            } else {
                $code = 'lainnya';
                if ($other === '') {
                    $other = $legacy;
                }
            }
        }

        if ($code === '') {
            return [null, ['reason_code' => ['Alasan pembatalan wajib dipilih.']]];
        }

        if (! array_key_exists($code, Order::CANCELLATION_REASONS)) {
            return [null, ['reason_code' => ['Alasan pembatalan tidak dikenali.']]];
        }

        if ($code === 'lainnya') {
            if ($other === '') {
                return [null, ['reason_other' => ['Deskripsi alasan lainnya wajib diisi.']]];
            }
            if (mb_strlen($other) > 500) {
                return [null, ['reason_other' => ['Deskripsi alasan lainnya maksimal 500 karakter.']]];
            }
        }

        $label = Order::CANCELLATION_REASONS[$code];

        return [[
            'code' => $code,
            'label' => $label,
            'other' => $code === 'lainnya' ? $other : null,
            'text' => $code === 'lainnya' ? $other : $label,
        ], null];
    }

    public function requestCancellation(Request $request, $id)
    {
        $customerId = (int) $request->user()->id;

        [$reason, $reasonErrors] = $this->resolveCancellationReason($request);
        if ($reason === null) {
            return $this->jsonResponse(
                'gagal',
                422,
                'Alasan pembatalan tidak valid',
                null,
                $reasonErrors
            );
        }

        try {
            $order = DB::transaction(function () use ($id, $customerId, $reason) {
                $order = Order::with(['items.product', 'courier', 'paymentMethod'])
                    ->lockForUpdate()
                    ->find($id);

                if (! $order) {
                    abort($this->jsonResponse('gagal', 404, 'Pesanan tidak ditemukan'));
                }

                if ((int) $order->customer_id !== $customerId) {
                    abort($this->jsonResponse('gagal', 403, 'Anda bukan pemilik pesanan ini.'));
                }

                if (! $order->isCancellationEligible()) {
                    abort($this->jsonResponse(
                        'gagal',
                        422,
                        'Pesanan tidak dapat diajukan pembatalan pada status saat ini.'
                    ));
                }

                $history = is_array($order->cancellation_history) ? $order->cancellation_history : [];
                $history[] = [
                    'by' => 'user',
                    'action' => 'requested',
                    'reason_code' => $reason['code'],
                    'reason_label' => $reason['label'],
                    'reason_other' => $reason['other'],
                    'reason' => $reason['text'],
                    'previous_status' => $order->status,
                    'at' => now()->toIso8601String(),
                ];

                $order->update([
                    'status' => 'cancellation_requested',
                    'cancellation_previous_status' => $order->status,
                    'cancellation_reason_code' => $reason['code'],
                    'cancellation_reason_other' => $reason['other'],
                    'cancellation_reason' => $reason['text'],
                    'cancellation_requested_at' => now(),
                    'cancellation_admin_approved_at' => null,
                    'cancellation_user_confirmed_at' => null,
                    'cancellation_rejected_reason' => null,
                    'cancellation_rejected_by' => null,
                    'cancellation_refund_status' => null,
                    'cancellation_refunded_at' => null,
                    'cancellation_history' => $history,
                ]);

                AppNotification::notifyUser(
                    $customerId,
                    'Permintaan Pembatalan Diajukan',
                    "Permintaan pembatalan pesanan {$order->nomor_pesanan} dengan alasan {$reason['label']} sedang menunggu persetujuan admin.",
                    'order',
                    $order->id,
                );

                return $order->fresh(['items.product', 'courier', 'paymentMethod']);
            });
        } catch (HttpResponseException $e) {
            return $e->getResponse();
        }

        return $this->jsonResponse(
            'sukses',
            200,
            'Permintaan pembatalan dikirim dan menunggu persetujuan admin',
            $order
        );
    }

    public function adminApproveCancellation(Request $request, $id)
    {
        if (($request->user()->role ?? null) !== 'admin') {
            return $this->jsonResponse('gagal', 403, 'Akses hanya tersedia untuk admin.');
        }

        try {
            $order = DB::transaction(function () use ($id) {
                $order = Order::with(['items.product', 'courier', 'paymentMethod'])
                    ->lockForUpdate()
                    ->find($id);

                if (! $order) {
                    abort($this->jsonResponse('gagal', 404, 'Pesanan tidak ditemukan'));
                }

                if ($order->status !== 'cancellation_requested') {
                    abort($this->jsonResponse('gagal', 422, 'Pesanan tidak sedang menunggu pembatalan'));
                }

                if ($order->cancellation_admin_approved_at !== null) {
                    abort($this->jsonResponse('gagal', 409, 'Permintaan pembatalan sudah disetujui sebelumnya.'));
                }

                $history = is_array($order->cancellation_history) ? $order->cancellation_history : [];
                $history[] = ['by' => 'admin', 'action' => 'approved', 'at' => now()->toIso8601String()];

                $order->update([
                    'cancellation_admin_approved_at' => now(),
                    'cancellation_history' => $history,
                ]);

                $paidNote = $order->isPaid()
                    ? ' Setelah Anda melakukan konfirmasi akhir, pengembalian dana akan diproses.'
                    : '';
                AppNotification::notifyUser(
                    (int) $order->customer_id,
                    'Pembatalan Disetujui Admin',
                    "Permintaan pembatalan pesanan {$order->nomor_pesanan} disetujui. Silakan lakukan konfirmasi akhir di detail pesanan.{$paidNote}",
                    'order',
                    $order->id,
                );

                return $order->fresh(['items.product', 'courier', 'paymentMethod']);
            });
        } catch (HttpResponseException $e) {
            return $e->getResponse();
        }

        return $this->jsonResponse(
            'sukses',
            200,
            'Admin menyetujui pembatalan. Menunggu konfirmasi akhir pengguna.',
            $order
        );
    }

    public function confirmCancellation(Request $request, $id)
    {
        $customerId = (int) $request->user()->id;

        $order = Order::where('customer_id', $customerId)->find($id);
        if (! $order) {
            return $this->jsonResponse('gagal', 404, 'Pesanan tidak ditemukan');
        }

        if ($order->status !== 'cancellation_requested') {
            return $this->jsonResponse('gagal', 422, 'Pesanan tidak sedang menunggu pembatalan');
        }

        if ($order->cancellation_admin_approved_at === null) {
            return $this->jsonResponse('gagal', 422, 'Menunggu persetujuan admin terlebih dahulu');
        }

        $reasonText = $order->cancellation_reason ?: 'Pembatalan pesanan';

        // Refund nyata dilakukan sebelum pembatalan difinalisasi. Bila gagal,
        // status tetap menunggu konfirmasi akhir dan stok belum dikembalikan.
        try {
            $refund = $this->payments->refundForCancellation($order, $reasonText);
        } catch (\Throwable $e) {
            $order->forceFill(['cancellation_refund_status' => 'failed'])->save();

            return $this->jsonResponse(
                'gagal',
                502,
                'Pembatalan belum dapat diselesaikan karena refund pembayaran gagal diproses. '
                    .'Silakan coba lagi atau hubungi admin. '.$e->getMessage(),
                $order->fresh(['items.product', 'courier', 'paymentMethod'])
            );
        }

        $refundStatus = $refund['status'];
        $refundMessage = $refund['message'];

        try {
            $final = DB::transaction(function () use ($customerId, $id, $refundStatus, $refundMessage) {
                $order = Order::with(['items.product'])
                    ->where('customer_id', $customerId)
                    ->whereKey($id)
                    ->lockForUpdate()
                    ->first();

                if (! $order) {
                    abort($this->jsonResponse('gagal', 404, 'Pesanan tidak ditemukan'));
                }

                if ($order->status !== 'cancellation_requested') {
                    abort($this->jsonResponse('gagal', 409, 'Pesanan sudah tidak menunggu pembatalan.'));
                }

                if ($order->cancellation_admin_approved_at === null) {
                    abort($this->jsonResponse('gagal', 422, 'Menunggu persetujuan admin terlebih dahulu'));
                }

                $history = is_array($order->cancellation_history) ? $order->cancellation_history : [];
                $history[] = [
                    'by' => 'user',
                    'action' => 'confirmed',
                    'refund_status' => $refundStatus,
                    'at' => now()->toIso8601String(),
                ];

                // Perubahan status ke dibatalkan memicu hook Order::booted() yang
                // mengembalikan stok tepat sekali (dijaga oleh stock_restored_at).
                $order->update([
                    'status' => 'dibatalkan',
                    'cancellation_user_confirmed_at' => now(),
                    'cancellation_refund_status' => $refundStatus,
                    'cancellation_refunded_at' => $refundStatus === 'refunded' ? now() : null,
                    'cancellation_history' => $history,
                ]);

                AppNotification::notifyUser(
                    $customerId,
                    'Pembatalan Pesanan Selesai',
                    "Pesanan {$order->nomor_pesanan} telah dibatalkan. {$refundMessage}",
                    'order',
                    $order->id,
                );

                return $order->fresh(['items.product', 'courier', 'paymentMethod', 'latestPayment', 'statusHistories']);
            });
        } catch (HttpResponseException $e) {
            return $e->getResponse();
        }

        $message = match ($refundStatus) {
            'refunded' => 'Pesanan dibatalkan dan refund pembayaran berhasil diproses.',
            'manual_processing' => 'Pesanan dibatalkan. Pengembalian dana pembayaran manual akan diproses admin toko.',
            default => 'Pesanan resmi dibatalkan',
        };

        return $this->jsonResponse('sukses', 200, $message, $final, null, [
            'refund_status' => $refundStatus,
            'refund_message' => $refundMessage,
        ]);
    }

    public function rejectCancellation(Request $request, $id)
    {
        if (($request->user()->role ?? null) !== 'admin') {
            return $this->jsonResponse('gagal', 403, 'Hanya admin yang dapat menolak permintaan pembatalan.');
        }

        $validator = Validator::make($request->all(), [
            'reason' => 'required|string|max:500',
        ]);

        if ($validator->fails()) {
            return $this->jsonResponse('gagal', 422, 'Alasan penolakan wajib diisi', null, $validator->errors());
        }

        $reason = trim((string) $validator->validated()['reason']);
        if ($reason === '') {
            return $this->jsonResponse('gagal', 422, 'Alasan penolakan wajib diisi', null, [
                'reason' => ['Alasan penolakan wajib diisi'],
            ]);
        }

        try {
            $order = DB::transaction(function () use ($id, $reason) {
                $order = Order::with(['items.product', 'courier', 'paymentMethod'])
                    ->lockForUpdate()
                    ->find($id);

                if (! $order) {
                    abort($this->jsonResponse('gagal', 404, 'Pesanan tidak ditemukan'));
                }

                if ($order->status !== 'cancellation_requested') {
                    abort($this->jsonResponse('gagal', 422, 'Pesanan tidak sedang menunggu pembatalan'));
                }

                $history = is_array($order->cancellation_history) ? $order->cancellation_history : [];
                $previousStatus = $order->cancellation_previous_status;
                if ($previousStatus === null) {
                    foreach (array_reverse($history) as $entry) {
                        if (($entry['action'] ?? null) === 'requested' && isset($entry['previous_status'])) {
                            $previousStatus = $entry['previous_status'];
                            break;
                        }
                    }
                }
                $restoreStatus = in_array($previousStatus, Order::CANCELLATION_ELIGIBLE_STATUSES, true)
                    ? $previousStatus
                    : 'menunggu_pembayaran';

                $history[] = [
                    'by' => 'admin',
                    'action' => 'rejected',
                    'reason' => $reason,
                    'at' => now()->toIso8601String(),
                ];

                $order->update([
                    'status' => $restoreStatus,
                    'cancellation_admin_approved_at' => null,
                    'cancellation_rejected_by' => 'admin',
                    'cancellation_rejected_reason' => $reason,
                    'cancellation_history' => $history,
                ]);

                AppNotification::notifyUser(
                    (int) $order->customer_id,
                    'Permintaan Pembatalan Ditolak',
                    "Permintaan pembatalan pesanan {$order->nomor_pesanan} ditolak admin. Alasan: {$reason}",
                    'order',
                    $order->id,
                );

                return $order->fresh(['items.product', 'courier', 'paymentMethod']);
            });
        } catch (HttpResponseException $e) {
            return $e->getResponse();
        }

        return $this->jsonResponse('sukses', 200, 'Permintaan pembatalan ditolak', $order);
    }

    private function statusLabel(string $status): string
    {
        return match ($status) {
            'menunggu_pembayaran' => 'Menunggu Pembayaran',
            'menunggu_konfirmasi' => 'Menunggu Verifikasi',
            'dibayar' => 'Sudah Dibayar',
            'diproses' => 'Sedang Diproses',
            'dikirim' => 'Dalam Pengiriman',
            'tiba' => 'Pesanan Tiba',
            'selesai' => 'Selesai',
            'dibatalkan' => 'Dibatalkan',
            'cancellation_requested', 'pending_cancellation' => 'Menunggu Pembatalan',
            default => ucfirst(str_replace('_', ' ', $status)),
        };
    }

    /**
     * GET /api/pesanan/{id}/lacak
     * Lini masa pelacakan dari status dan waktu nyata di backend. Tidak ada
     * klaim pelacakan GPS kurir real-time karena API kurir belum tersedia.
     */
    public function trackingHistory(Request $request, $id)
    {
        $order = Order::with(['items.product', 'courier', 'paymentMethod', 'latestPayment'])
            ->where('customer_id', (int) $request->user()->id)
            ->find($id);

        if (! $order) {
            return $this->jsonResponse('gagal', 404, 'Pesanan tidak ditemukan');
        }

        $history = $order->statusHistories()
            ->get()
            ->map(fn ($item): array => $item->toApiArray())
            ->values()
            ->all();

        $tracking = [
            'order_id' => $order->id,
            'order_number' => $order->nomor_pesanan,
            'courier_name' => $order->courier?->nama,
            'courier_code' => $order->courier?->kode,
            'tracking_number' => $order->tracking_number,
            'destination' => $order->alamat_penerima,
            'recipient' => $order->nama_penerima,
            'order_date' => $order->created_at?->toIso8601String(),
            'latest_status' => $order->status,
            'latest_status_label' => $this->statusLabel((string) $order->status),
            'shipping_note' => $order->shipping_note,
            'courier_tracking_available' => false,
            'tracking_note' => 'Pelacakan lokasi real-time kurir belum tersedia. Status pesanan diperbarui oleh toko berdasarkan proses pengiriman.',
            'history' => $history,
            'cancellation_reason' => $order->cancellation_reason,
            'cancellation_refund_status' => $order->cancellation_refund_status,
        ];

        return $this->jsonResponse('sukses', 200, 'Status pelacakan pesanan berhasil diambil', [
            'order' => $order,
            'tracking' => $tracking,
            'steps' => $order->trackingTimeline(),
        ]);
    }

    /**
     * PATCH /api/pesanan/{id}/pengiriman (admin)
     * Memperbarui resi, catatan pengiriman, status dikemas, dan/atau status
     * pengiriman manual. Setiap perubahan status/jejak dicatat dengan waktu nyata.
     */
    public function updateShipping(Request $request, $id)
    {
        if (($request->user()->role ?? null) !== 'admin') {
            return $this->jsonResponse('gagal', 403, 'Akses hanya tersedia untuk admin.');
        }

        $validator = Validator::make($request->all(), [
            'tracking_number' => 'sometimes|nullable|string|max:100',
            'shipping_note' => 'sometimes|nullable|string|max:1000',
            'packed' => 'sometimes|boolean',
            'status' => 'sometimes|string|in:diproses,dikirim,tiba,selesai',
        ]);

        if ($validator->fails()) {
            return $this->jsonResponse('gagal', 422, 'Validasi gagal', null, $validator->errors());
        }

        $validated = $validator->validated();

        try {
            $order = DB::transaction(function () use ($id, $request, $validated) {
                $order = Order::with(['items.product', 'courier', 'paymentMethod'])
                    ->lockForUpdate()
                    ->find($id);

                if (! $order) {
                    abort($this->jsonResponse('gagal', 404, 'Pesanan tidak ditemukan'));
                }

                $updates = [];
                if ($request->exists('tracking_number')) {
                    $updates['tracking_number'] = isset($validated['tracking_number'])
                        ? trim((string) $validated['tracking_number'])
                        : null;
                }
                if ($request->exists('shipping_note')) {
                    $updates['shipping_note'] = isset($validated['shipping_note'])
                        ? trim((string) $validated['shipping_note'])
                        : null;
                }
                if (($validated['packed'] ?? false) && $order->packed_at === null) {
                    $updates['packed_at'] = now();
                }

                $nextStatus = $validated['status'] ?? null;
                if ($nextStatus !== null && $nextStatus !== $order->status) {
                    if (! $order->canTransitionTo($nextStatus)) {
                        abort($this->jsonResponse('gagal', 409, 'Perubahan status pesanan tidak diizinkan.'));
                    }
                    $updates['status'] = $nextStatus;
                    if ($nextStatus === 'dikirim' && $order->dikirim_at === null) {
                        $updates['dikirim_at'] = now();
                    }
                    if ($nextStatus === 'tiba' && $order->tiba_at === null) {
                        $updates['tiba_at'] = now();
                    }
                    if ($nextStatus === 'selesai' && $order->selesai_at === null) {
                        $updates['selesai_at'] = now();
                    }
                }

                if ($updates !== []) {
                    $order->update($updates);
                }

                return $order->fresh(['items.product', 'courier', 'paymentMethod', 'latestPayment', 'statusHistories']);
            });
        } catch (HttpResponseException $e) {
            return $e->getResponse();
        }

        return $this->jsonResponse('sukses', 200, 'Informasi pengiriman berhasil diperbarui', $order);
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

        $orderId = $order->id;
        $userId = (int) $order->customer_id;
        $order->delete();

        AppNotification::notifyUser(
            $userId,
            'Riwayat Pesanan Dihapus',
            'Pesanan '.$order->nomor_pesanan.' telah dihapus dari riwayat Anda.',
            'order',
            $orderId,
        );

        return $this->jsonResponse('sukses', 200, 'Pesanan berhasil dihapus dari riwayat');
    }
}
