<?php

namespace App\Http\Controllers;

use App\Services\DigitalStock;
use App\Services\TradeService;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;

class ShopController
{
    public function __construct(private TradeService $trade) {}

    public function index(Request $request)
    {
        $q = mb_substr(trim((string) $request->string('q')), 0, 80);
        $categories = config('marketplace.categories');
        $kind = (string) $request->string('jenis');
        $kind = isset($categories[$kind]) ? $kind : '';
        $shopId = max(0, $request->integer('toko'));
        $shops = DB::select('SELECT idtoko, nama FROM toko ORDER BY nama');
        $products = DB::select("SELECT * FROM vw_etalase WHERE (nama LIKE ? OR nama_toko LIKE ? OR kategori LIKE ?)
            AND (?='' OR jenis=?) AND (?=0 OR idtoko=?) ORDER BY idbarang",
            ["%$q%", "%$q%", "%$q%", $kind, $kind, $shopId, $shopId]);

        return view('catalog', compact('products', 'q', 'kind', 'shopId', 'categories', 'shops'));
    }

    public function product(int $id)
    {
        $product = DB::selectOne('SELECT * FROM vw_etalase WHERE idbarang=?', [$id]);
        abort_unless($product, 404);
        $related = DB::select('SELECT * FROM vw_etalase WHERE idbarang<>?
            ORDER BY (jenis=?) DESC, idbarang LIMIT 3', [$id, $product->jenis]);

        return view('shop.product', compact('product', 'related'));
    }

    public function cart(Request $request)
    {
        $cart = $request->session()->get('cart', []);
        $items = $this->trade->basket($cart, false);
        $request->session()->put('cart', array_intersect_key($cart, array_flip(array_column($items, 'idbarang'))));
        $total = array_sum(array_column($items, 'subtotal'));

        return view('shop.cart', compact('items', 'total'));
    }

    public function add(Request $request, int $id)
    {
        $count = $request->session()->get("cart.$id", 0) + 1;
        if ($count > 99 || ($count === 1 && count(session('cart', [])) >= 30)) {
            return back()->withErrors(['cart' => 'Batas keranjang 30 produk dan 99 unit per produk.']);
        }
        $this->trade->basket([$id => $count]);
        $request->session()->put("cart.$id", $count);

        return to_route('cart')->with('success', 'Produk masuk ke keranjang.');
    }

    public function update(Request $request, int $id)
    {
        $request->validate(['jumlah' => 'required|integer|between:0,99']);
        abort_unless($request->session()->has("cart.$id"), 404);
        $qty = $request->integer('jumlah');
        if ($qty === 0) {
            $request->session()->forget("cart.$id");
        } else {
            $this->trade->basket([$id => $qty]);
            $request->session()->put("cart.$id", $qty);
        }

        return to_route('cart');
    }

    private function selection(Request $request): array
    {
        $request->validate(['beli' => 'nullable|integer|min:1|max:2147483647']);

        return $request->filled('beli') ? [$request->integer('beli') => 1] : $request->session()->get('cart', []);
    }

    public function checkout(Request $request)
    {
        $cart = $this->selection($request);
        if (! $cart) {
            return to_route('cart');
        }
        $items = $this->trade->basket($cart);
        $total = array_sum(array_column($items, 'subtotal'));
        $beli = $request->filled('beli') ? $request->integer('beli') : null;
        $quote = $this->trade->quote($items);

        return view('shop.checkout', compact('items', 'total', 'beli', 'quote'));
    }

    public function store(Request $request)
    {
        $data = $request->validate([
            'email' => 'required|email|max:190', 'quote' => 'required|string|size:64',
            'margin_aktif' => 'prohibited', 'margin_persen' => 'prohibited', 'total' => 'prohibited',
        ]);
        $token = $this->trade->create($this->selection($request), $data['quote'],
            mb_strtolower($data['email']), session('buyer.iduser'));
        if (! $request->filled('beli')) {
            $request->session()->forget('cart');
        }

        return to_route('order', $token);
    }

    public function order(string $token, DigitalStock $stock)
    {
        $order = DB::selectOne('SELECT * FROM pesanan WHERE token=?', [$token]);
        $this->trade->authorize($order, session('buyer.iduser'));
        $items = DB::select('SELECT * FROM item_pesanan WHERE idpesanan=? ORDER BY idbarang', [$order->idpesanan]);
        $access = $order->status === 'lunas' ? $stock->forSale($order->idpenjualan) : [];
        foreach ($items as $item) {
            $item->akses = $access[$item->idbarang] ?? [];
        }

        return response()->view('shop.order', compact('order', 'items'))
            ->header('Cache-Control', 'private, no-store')->header('Referrer-Policy', 'no-referrer');
    }

    public function pay(Request $request, string $token)
    {
        abort_unless(app()->environment('local', 'testing') && config('marketplace.demo_payment'), 403);
        $request->validate(['versi' => 'required|integer|min:1']);
        $this->trade->pay($token, $request->integer('versi'), session('buyer.iduser'));

        return to_route('order', $token);
    }
}
