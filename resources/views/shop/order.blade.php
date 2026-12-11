@extends('layouts.store')
@section('title', ($order->status === 'lunas' ? 'Struk ' : 'Pembayaran ').$order->kode)
@section('content')
@php($paid = $order->status === 'lunas')
<div class="receipt">
    <a href="{{ route('catalog') }}#katalog" class="back no-print"><svg class="ico"><use href="#back"/></svg>Kembali ke katalog</a>
    <div class="sheet">
        <div class="row">
            <span class="brand print-only">Rasentra</span>
            <span class="status {{ $paid ? '' : 'pending' }}">@if($paid)<svg class="ico"><use href="#tick"/></svg>@endif{{ $paid ? 'Lunas' : 'Menunggu pembayaran' }}</span>
            @if($paid)<button class="btn outline small no-print" type="button" onclick="window.print()"><svg class="ico"><use href="#print"/></svg>Cetak struk</button>@endif
        </div>
        <h1>{{ $paid ? 'Struk pembelian' : 'Pembayaran' }}</h1>
        <p class="muted">{{ $order->kode }} · {{ date('d/m/Y, H:i', strtotime($order->created_at)) }}</p>
        <p class="muted">{{ $order->email }}</p>
        <div class="lines">
            @foreach($items as $item)
                <div class="row">
                    <div>
                        <div class="seller">{{ $item->nama_toko }}</div>
                        <h3>{{ $item->nama_produk }}</h3>
                        <span class="muted">{{ $item->jumlah }} × Rp{{ number_format($item->harga_satuan, 0, ',', '.') }}</span>
                    </div>
                    <strong>Rp{{ number_format($item->subtotal, 0, ',', '.') }}</strong>
                </div>
            @endforeach
        </div>
        <div class="row total"><b>{{ $paid ? 'Total dibayar' : 'Total bayar' }}</b><strong>Rp{{ number_format($order->total, 0, ',', '.') }}</strong></div>
        @if(!$paid && app()->environment('local', 'testing') && config('marketplace.demo_payment'))
            <form class="no-print" method="post" action="{{ route('order.pay', $order->token) }}">
                @csrf
                <input type="hidden" name="versi" value="{{ $order->versi }}">
                <button class="btn full">Simulasikan pembayaran</button>
                <p class="muted center">Simulasi ini tidak memotong saldo.</p>
            </form>
        @elseif(!$paid)
            <p class="muted">Pembayaran online belum tersedia.</p>
        @endif
    </div>
    @if($paid)
        <section class="sheet access no-print">
            <h2>Akses produk</h2>
            @foreach($items as $item)
                <h3>{{ $item->nama_produk }}</h3>
                @forelse($item->akses as $access)
                    @if(str_starts_with($access, 'https://') && filter_var($access, FILTER_VALIDATE_URL))
                        <a class="link secret" target="_blank" rel="noopener noreferrer" href="{{ $access }}">Buka tautan aktivasi <svg class="ico"><use href="#right"/></svg></a>
                    @else
                        <code class="secret">{{ $access }}</code>
                    @endif
                @empty
                    <p class="muted">Akses sedang disiapkan.</p>
                @endforelse
            @endforeach
            <p class="muted hint">Simpan tautan halaman ini untuk membuka pesanan kembali. Jangan bagikan tautan atau data aksesmu.</p>
        </section>
        <div class="no-print save-order">
            @if(!$order->idpembeli && !session('buyer.username'))
                <a class="btn outline" href="{{ route('buyer.login', ['token'=>$order->token]) }}">Masuk untuk menyimpan riwayat</a>
            @elseif(!$order->idpembeli)
                <form action="{{ route('order.claim', $order->token) }}" method="post">@csrf<button class="btn outline">Simpan ke riwayat pembelian</button></form>
            @elseif(session('buyer.username'))
                <a class="btn outline" href="{{ route('buyer.history') }}">Lihat riwayat pembelian</a>
            @endif
        </div>
    @endif
</div>
@endsection
