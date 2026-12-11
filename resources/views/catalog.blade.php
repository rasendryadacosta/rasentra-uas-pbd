@extends('layouts.store')
@section('title', 'Produk & layanan digital')
@section('content')
@if($q === '' && !$kind)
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
        @if($q !== '')
            <a class="link" href="{{ route('catalog', $kind ? ['jenis'=>$kind] : []) }}#katalog">Hapus pencarian</a>
        @endif
    </div>
    <nav class="filters" aria-label="Kategori">
        @foreach(['' => 'Semua'] + $categories as $code => $label)
            <a href="{{ route('catalog', array_filter(['jenis'=>$code, 'q'=>$q], fn($v) => $v !== '')) }}#katalog" @if($kind === (string)$code) aria-current="true" @endif>{{ $label }}</a>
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
