@extends('layouts.store')
@section('title', 'Keranjang')
@section('content')
<a class="back" href="{{ route('catalog') }}#katalog"><svg class="ico"><use href="#back"/></svg>Lanjut belanja</a>
<h1>Keranjang</h1>
@if(count($items))
    <div class="checkout">
        <section class="sheet">
            @include('shop.items', ['change'=>true])
        </section>
        <aside class="sheet summary">
            <h2>Ringkasan belanja</h2>
            <div class="row"><span>Jumlah produk</span><b>{{ array_sum(array_column($items, 'jumlah')) }}</b></div>
            <div class="row total"><b>Total</b><strong>Rp{{ number_format($total, 0, ',', '.') }}</strong></div>
            <a class="btn full" href="{{ route('checkout') }}">Lanjut checkout <svg class="ico"><use href="#right"/></svg></a>
        </aside>
    </div>
@else
    <div class="empty">
        <svg class="ico"><use href="#cart"/></svg>
        <h2>Keranjangmu masih kosong</h2>
        <p>Simpan produk di sini untuk dibeli nanti.</p>
        <a class="btn" href="{{ route('catalog') }}#katalog">Jelajahi produk</a>
    </div>
@endif
@endsection
