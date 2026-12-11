@extends('layouts.store')
@section('title', $product->nama)
@section('content')
<a class="back" href="{{ route('catalog') }}#katalog"><svg class="ico"><use href="#back"/></svg>Katalog produk</a>
<article class="detail">
    @include('shop.art')
    <div class="detail-copy">
        <a class="seller link" href="{{ route('catalog', ['toko'=>$product->idtoko]) }}#katalog"><svg class="ico"><use href="#store"/></svg>{{ $product->nama_toko }}</a>
        <h1>{{ $product->nama }}</h1>
        <strong class="price">Rp{{ number_format($product->harga_jual, 0, ',', '.') }}</strong>
        <p class="description">{{ $product->deskripsi }}</p>
        <dl class="spec">
            <div><dt>Kategori</dt><dd>{{ $product->kategori }}</dd></div>
            <div><dt>Pengiriman</dt><dd>{{ ['akun'=>'ID dan kata sandi', 'tautan'=>'Tautan aktivasi', 'kode'=>'Kode lisensi', 'konsultasi'=>'Konsultasi WhatsApp'][$product->pengiriman] }}</dd></div>
            @if($product->pengiriman !== 'konsultasi')
                <div><dt>Stok</dt><dd>{{ $product->stok > 0 ? $product->stok.' tersedia' : 'Habis' }}</dd></div>
            @endif
        </dl>
        <div class="actions">@include('shop.actions', ['compact'=>false])</div>
    </div>
</article>
@if(count($related))
    <section class="catalog">
        <h2>Produk lainnya</h2>
        <div class="grid">
            @foreach($related as $other)
                @include('shop.card', ['product'=>$other])
            @endforeach
        </div>
    </section>
@endif
@endsection
