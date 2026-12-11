@extends('layouts.store')
@section('title', 'Produk & layanan digital')
@section('content')
@if($q === '' && !$kind && !$shopId)
    <section class="hero">
        <div class="hero-copy">
            <h1>Langganan digital,<br><span>tanpa ribet.</span></h1>
            <p>Pilih paket, bayar, lalu buka aksesmu langsung di halaman pesanan.</p>
            <a class="btn lime" href="#katalog">Jelajahi produk <svg class="ico"><use href="#arrow"/></svg></a>
        </div>
        <img src="{{ asset('store/hero.svg') }}" class="hero-art" alt="" fetchpriority="high">
    </section>
@endif
<section id="katalog" class="catalog">
    <div class="row catalog-title">
        <h2>{{ $q !== '' ? 'Hasil untuk “'.$q.'”' : 'Katalog produk' }}</h2>
        <form class="shop-filter" action="{{ route('catalog') }}#katalog" method="get">
            @if($q !== '')<input type="hidden" name="q" value="{{ $q }}">@endif
            @if($kind)<input type="hidden" name="jenis" value="{{ $kind }}">@endif
            <svg class="ico"><use href="#store"/></svg>
            <select aria-label="Filter toko" name="toko" onchange="this.form.requestSubmit()">
                <option value="">Semua toko</option>
                @foreach($shops as $shop)
                    <option value="{{ $shop->idtoko }}" @selected($shopId == $shop->idtoko)>{{ $shop->nama }}</option>
                @endforeach
            </select>
            <svg class="ico"><use href="#down"/></svg>
            <noscript><button>Terapkan</button></noscript>
        </form>
    </div>
    <nav class="filters" aria-label="Kategori">
        @foreach(['' => 'Semua'] + $categories as $code => $label)
            <a href="{{ route('catalog', array_filter(['jenis'=>$code, 'q'=>$q, 'toko'=>$shopId], fn($v) => $v !== '' && $v !== 0 && $v !== null)) }}#katalog" @if($kind === (string)$code) aria-current="true" @endif>{{ $label }}</a>
        @endforeach
    </nav>
    @if(count($products))
        <div class="grid">
            @foreach($products as $product)
                @include('shop.card', ['product'=>$product])
            @endforeach
        </div>
    @else
        <div class="empty">
            <svg class="ico"><use href="#search"/></svg>
            <h2>Produk belum ditemukan</h2>
            <p>Coba kata kunci lain atau pilih kategori yang berbeda.</p>
            <a class="btn" href="{{ route('catalog') }}#katalog">Lihat semua produk</a>
        </div>
    @endif
</section>
@endsection
