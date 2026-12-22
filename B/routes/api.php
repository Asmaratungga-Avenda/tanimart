<?php

use App\Http\Controllers\Api\AddressController;
use App\Http\Controllers\CartController;
use App\Http\Controllers\CheckoutController;
use App\Http\Controllers\AuthController;
use App\Http\Controllers\KurirController;
use App\Http\Controllers\MidtransNotificationController;
use App\Http\Controllers\NotificationController;
use App\Http\Controllers\OrderDocumentationController;
use App\Http\Controllers\PaymentController;
use App\Http\Controllers\ProductController;
use App\Http\Controllers\ProductRatingController;
use App\Http\Controllers\ProfileController;
use App\Http\Controllers\ShippingController;
use Illuminate\Support\Facades\Route;

Route::prefix('auth')->group(function () {
    Route::post('/register', [AuthController::class, 'register'])->middleware('throttle:5,1');
    Route::post('/login', [AuthController::class, 'login'])->middleware('throttle:5,1');
    Route::post('/google', [AuthController::class, 'google'])->middleware('throttle:10,1');
    Route::middleware('auth:sanctum')->group(function () {
        Route::get('/me', [AuthController::class, 'me']);
        Route::post('/logout', [AuthController::class, 'logout']);
    });
});

Route::get('/kurir', [CheckoutController::class, 'couriers']);
Route::get('/couriers', [CheckoutController::class, 'couriers']);
Route::get('/metode-pembayaran', [CheckoutController::class, 'paymentMethods']);
Route::get('/payment-methods', [CheckoutController::class, 'paymentMethods']);
Route::get('/wilayah', [KurirController::class, 'index']);

Route::post('/midtrans/notification', [MidtransNotificationController::class, 'handle'])
    ->middleware('throttle:120,1');

Route::middleware('throttle:120,1')->group(function () {
    Route::get('/banners', [ProductController::class, 'banners']);
    Route::get('/banner', [ProductController::class, 'banners']);
    Route::get('/kategori', [ProductController::class, 'categories']);
    Route::get('/categories', [ProductController::class, 'categories']);
    Route::get('/products', [ProductController::class, 'index']);
    Route::get('/products/{id}', [ProductController::class, 'show']);
    Route::get('/produk', [ProductController::class, 'index']);
    Route::get('/produk/{id}/rating', [ProductRatingController::class, 'index']);
    Route::get('/produk/{id}', [ProductController::class, 'show']);
});

Route::middleware('auth:sanctum')->prefix('profile')->group(function () {
    Route::post('/avatar', [ProfileController::class, 'updateAvatar']);
    Route::delete('/avatar', [ProfileController::class, 'destroyAvatar']);
});

Route::middleware('auth:sanctum')->group(function () {
    Route::get('/addresses', [AddressController::class, 'index']);
    Route::post('/addresses', [AddressController::class, 'store']);
    Route::put('/addresses/{id}', [AddressController::class, 'update']);
    Route::delete('/addresses/{id}', [AddressController::class, 'destroy']);
    Route::get('/shipping/status', [ShippingController::class, 'status']);
    Route::get('/shipping/destinations', [ShippingController::class, 'destinations'])->middleware('throttle:30,1');
    Route::post('/shipping/resolve-destination', [ShippingController::class, 'resolveDestination'])->middleware('throttle:30,1');
    Route::post('/shipping/cost', [ShippingController::class, 'cost'])->middleware('throttle:30,1');

    Route::middleware('throttle:60,1')->group(function () {
        Route::get('/keranjang', [CartController::class, 'index']);
        Route::post('/keranjang', [CartController::class, 'store']);
        Route::put('/keranjang/{id}', [CartController::class, 'update']);
        Route::delete('/keranjang/{id}', [CartController::class, 'destroy']);
        Route::delete('/keranjang', [CartController::class, 'clear']);

        Route::get('/cart', [CartController::class, 'index']);
        Route::post('/cart', [CartController::class, 'store']);
        Route::put('/cart/{id}', [CartController::class, 'update']);
        Route::delete('/cart/{id}', [CartController::class, 'destroy']);
    });

    Route::post('/checkout', [CheckoutController::class, 'store'])->middleware('throttle:30,1');
    Route::get('/checkout/{id}', [CheckoutController::class, 'show']);
    Route::get('/pesanan', [CheckoutController::class, 'index']);
    Route::get('/pesanan/{id}/tracking', [CheckoutController::class, 'tracking'])->middleware('throttle:60,1');
    Route::get('/pesanan/{id}', [CheckoutController::class, 'show']);
    Route::post('/pesanan/{id}/dokumentasi', [OrderDocumentationController::class, 'store'])->middleware('throttle:30,1');
    Route::get('/pesanan/{id}/dokumentasi', [OrderDocumentationController::class, 'index']);
    Route::get('/pesanan/{id}/dokumentasi/{documentation}/file', [OrderDocumentationController::class, 'file']);
    Route::put('/pesanan/{id}', [CheckoutController::class, 'updateOrder'])->middleware('throttle:30,1');
    Route::post('/pesanan/{id}/ajukan-batal', [CheckoutController::class, 'requestCancellation'])->middleware('throttle:20,1');
    Route::post('/pesanan/{id}/konfirmasi-batal', [CheckoutController::class, 'confirmCancellation'])->middleware('throttle:20,1');
    Route::get('/pesanan/{id}/lacak', [CheckoutController::class, 'trackingHistory']);
    Route::delete('/pesanan/{id}', [CheckoutController::class, 'destroy']);
    Route::post('/pesanan/{id}/pembayaran', [CheckoutController::class, 'pembayaran'])->middleware('throttle:30,1');
    Route::post('/pesanan/{id}/selesai', [CheckoutController::class, 'selesai'])->middleware('throttle:30,1');
    Route::get('/pembayaran/banks', [PaymentController::class, 'banks']);
    Route::post('/pesanan/{id}/pembayaran/midtrans', [PaymentController::class, 'start'])->middleware('throttle:20,1');
    Route::get('/pesanan/{id}/pembayaran', [PaymentController::class, 'show']);
    Route::post('/pesanan/{id}/pembayaran/refresh', [PaymentController::class, 'refresh'])->middleware('throttle:30,1');
    Route::get('/pesanan/{id}/pembayaran/riwayat', [PaymentController::class, 'history']);
    Route::get('/orders', [CheckoutController::class, 'index']);
    Route::get('/orders/{id}', [CheckoutController::class, 'show']);

    Route::post('/produk/{id}/rating', [ProductRatingController::class, 'store'])->middleware('throttle:30,1');

    Route::get('/notifications', [NotificationController::class, 'index']);
    Route::patch('/notifications/read-all', [NotificationController::class, 'markAllRead']);
    Route::patch('/notifications/{id}/read', [NotificationController::class, 'markRead']);

    Route::middleware('admin')->group(function () {
        Route::patch('/checkout/{id}/status', [CheckoutController::class, 'updateStatus']);
        Route::patch('/pesanan/{id}/status', [CheckoutController::class, 'updateStatus']);
        Route::post('/pesanan/{id}/kirim', [CheckoutController::class, 'kirim']);
        Route::post('/pesanan/{id}/setujui-batal', [CheckoutController::class, 'adminApproveCancellation']);
        Route::post('/pesanan/{id}/tolak-batal', [CheckoutController::class, 'rejectCancellation']);
        Route::patch('/pesanan/{id}/pengiriman', [CheckoutController::class, 'updateShipping']);
        Route::patch('/orders/{id}/status', [CheckoutController::class, 'updateStatus']);
        Route::post('/produk/{id}/rating/{ratingId}/balasan', [ProductRatingController::class, 'reply']);
        Route::post('/produk', [ProductController::class, 'store']);
        Route::put('/produk/{id}', [ProductController::class, 'update']);
        Route::delete('/produk/{id}', [ProductController::class, 'destroy']);
        Route::delete('/kurir/{id}', [KurirController::class, 'destroy']);
        Route::delete('/couriers/{id}', [KurirController::class, 'destroy']);
        Route::delete('/wilayah/{id}', [KurirController::class, 'destroy']);
    });
});
