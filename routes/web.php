<?php

use App\Http\Controllers\AccountController;
use App\Http\Controllers\MarketPanelController;
use App\Http\Controllers\ShopController;
use App\Http\Controllers\StaffController;
use App\Http\Controllers\StaffSessionController;
use Illuminate\Support\Facades\Route;

Route::get('/', [ShopController::class, 'index'])->name('catalog');
Route::get('/produk/{id}', [ShopController::class, 'product'])->whereNumber('id')->name('product');
Route::get('/keranjang', [ShopController::class, 'cart'])->name('cart');
Route::post('/keranjang/{id}', [ShopController::class, 'add'])->whereNumber('id')->name('cart.add');
Route::patch('/keranjang/{id}', [ShopController::class, 'update'])->whereNumber('id')->name('cart.update');
Route::get('/checkout', [ShopController::class, 'checkout'])->name('checkout');
Route::post('/checkout', [ShopController::class, 'store'])->middleware('throttle:20,1')->name('checkout.store');
Route::pattern('token', '[a-f0-9]{64}');
Route::get('/pesanan/{token}', [ShopController::class, 'order'])->name('order');
Route::post('/pesanan/{token}/bayar', [ShopController::class, 'pay'])->middleware('throttle:20,1')->name('order.pay');
Route::post('/pesanan/{token}/simpan', [AccountController::class, 'claim'])->name('order.claim');
Route::get('/masuk', [AccountController::class, 'login'])->name('buyer.login');
Route::post('/masuk', [AccountController::class, 'authenticate'])->middleware('throttle:8,1')->name('buyer.auth');
Route::post('/daftar', [AccountController::class, 'register'])->middleware('throttle:8,1')->name('buyer.register');
Route::get('/riwayat', [AccountController::class, 'history'])->name('buyer.history');
Route::post('/keluar', [AccountController::class, 'logout'])->name('buyer.logout');

Route::get('/login', [StaffSessionController::class, 'create'])->name('login');
Route::post('/login', [StaffSessionController::class, 'store'])->middleware('throttle:8,1')->name('login.store');
Route::post('/logout', [StaffSessionController::class, 'destroy'])->name('logout');

Route::prefix('penjual')->name('seller.')->middleware('staff:seller')->group(function () {
    Route::get('/', [MarketPanelController::class, 'seller'])->name('dashboard');
    Route::post('/profil', [MarketPanelController::class, 'profile'])->name('profile');
    Route::post('/produk', [MarketPanelController::class, 'offer'])->name('offer');
    Route::patch('/produk/{id}', [MarketPanelController::class, 'edit'])->whereNumber('id')->name('edit');
    Route::post('/akses', [MarketPanelController::class, 'addAccess'])->name('access.store');
});

Route::middleware('staff')->group(function () {
    Route::post('/petugas/margin', [StaffController::class, 'saveMargin'])->name('staff.margin');
    Route::get('/petugas/pesanan', [MarketPanelController::class, 'orders'])->name('staff.orders');
    Route::patch('/petugas/pesanan/{id}', [MarketPanelController::class, 'reprice'])->whereNumber('id')->name('staff.orders.update');
    Route::get('/petugas/akses', [MarketPanelController::class, 'access'])->name('staff.access');
    Route::post('/petugas/akses', [MarketPanelController::class, 'addAccess'])->name('staff.access.store');

    Route::prefix('petugas')->name('staff.')->group(function () {
        Route::get('/', [StaffController::class, 'dashboard'])->name('dashboard');

        Route::get('/barang', [StaffController::class, 'products'])->name('products');
        Route::post('/barang', [StaffController::class, 'storeProduct'])->name('products.store');
        Route::put('/barang/{id}', [StaffController::class, 'updateProduct'])->whereNumber('id')->name('products.update');
        Route::delete('/barang/{id}', [StaffController::class, 'destroyProduct'])->whereNumber('id')->name('products.destroy');

        Route::get('/pengadaan', [StaffController::class, 'procurement'])->name('procurement');
        Route::post('/pengadaan', [StaffController::class, 'storeOrder'])->name('procurement.store');
        Route::get('/pengadaan/{id}', [StaffController::class, 'showOrder'])->whereNumber('id')->name('procurement.show');

        Route::get('/penerimaan', [StaffController::class, 'receipts'])->name('receipts');
        Route::post('/penerimaan', [StaffController::class, 'storeReceipt'])->name('receipts.store');
        Route::get('/penerimaan/{id}', [StaffController::class, 'showReceipt'])->whereNumber('id')->name('receipts.show');
        Route::post('/penerimaan/{id}/sahkan', [StaffController::class, 'postReceipt'])->whereNumber('id')->name('receipts.post');

        Route::get('/penjualan', [StaffController::class, 'sales'])->name('sales');
        Route::post('/penjualan', [StaffController::class, 'storeSale'])->name('sales.store');
        Route::get('/penjualan/{id}', [StaffController::class, 'showSale'])->whereNumber('id')->name('sales.show');

        Route::get('/retur', [StaffController::class, 'returns'])->name('returns');
        Route::post('/retur', [StaffController::class, 'storeReturn'])->name('returns.store');

        Route::get('/kartu-stok', [StaffController::class, 'stock'])->name('stock');
    });
});
