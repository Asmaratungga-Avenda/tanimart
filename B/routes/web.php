<?php

use App\Models\Category;
use App\Models\Product;
use Filament\Http\Middleware\Authenticate;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Route;
use Illuminate\Support\Facades\Storage;

Route::get('/', function () {
    return redirect('/admin/login');
});

Route::match(['GET', 'OPTIONS'], '/storage/{path}', function ($path) {
    $headers = [
        'Access-Control-Allow-Origin' => '*',
        'Access-Control-Allow-Methods' => 'GET, OPTIONS',
        'Access-Control-Allow-Headers' => '*',
        'Cache-Control' => 'public, max-age=86400',
    ];

    if (request()->isMethod('OPTIONS')) {
        return response()->noContent(204, $headers);
    }

    $disk = Storage::disk('public');
    abort_unless($disk->exists($path), 404);

    return $disk->response($path, null, $headers);
})->where('path', '.*');

Route::middleware([Authenticate::class, 'admin'])->group(function () {
    Route::post('/admin/products/{id}/update-image', function ($id, Request $request) {
        $product = Product::findOrFail($id);
        $product->update(['gambar' => $request->input('gambar')]);
        return redirect('/admin/products/' . $id . '/edit')->with('success', 'Gambar produk berhasil diperbarui.');
    })->name('admin.products.update-image');

    Route::post('/admin/categories/{id}/update-image', function ($id, Request $request) {
        $category = Category::findOrFail($id);
        $category->update(['gambar' => $request->input('gambar')]);
        return redirect('/admin/categories/' . $id . '/edit')->with('success', 'Gambar kategori berhasil diperbarui.');
    })->name('admin.categories.update-image');
});
