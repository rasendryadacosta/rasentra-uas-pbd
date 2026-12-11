@extends('layouts.store')
@section('title', 'Checkout')
@section('content')
<a class="back" href="{{ $beli ? route('product', $beli) : route('cart') }}"><svg class="ico"><use href="#back"/></svg>Kembali</a>
<h1>Checkout</h1>
<form class="checkout" action="{{ route('checkout.store') }}" method="post">
    @csrf
    @if($beli)<input type="hidden" name="beli" value="{{ $beli }}">@endif
    <input type="hidden" name="quote" value="{{ $quote }}">
    <div class="stack">
        <section class="sheet">
            <h2>Detail pesanan</h2>
            @include('shop.items', ['change'=>false])
        </section>
        <section class="sheet">
            <label class="field">Email pembeli
                <input type="email" name="email" maxlength="190" value="{{ old('email', session('buyer.email')) }}" placeholder="nama@email.com" autocomplete="email" required>
            </label>
            <p class="muted hint">Struk dan akses produk tersedia di halaman pesanan setelah pembayaran.</p>
        </section>
    </div>
    <aside class="sheet summary">
        <h2>Ringkasan pembayaran</h2>
        <div class="row"><span>Jumlah produk</span><b>{{ array_sum(array_column($items, 'jumlah')) }}</b></div>
        <div class="row total"><b>Total bayar</b><strong>Rp{{ number_format($total, 0, ',', '.') }}</strong></div>
        <button class="btn full">Buat pesanan <svg class="ico"><use href="#right"/></svg></button>
        @if(!session('buyer.username'))<p class="muted center">Kamu bisa lanjut tanpa akun.</p>@endif
    </aside>
</form>
@endsection
