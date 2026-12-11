@extends('layouts.store')
@section('title', 'Riwayat pembelian')
@section('content')
<div class="history">
    <a class="back" href="{{ route('catalog') }}#katalog"><svg class="ico"><use href="#back"/></svg>Lanjut belanja</a>
    <h1>Riwayat pembelian</h1>
    <div class="stack">
        @forelse($orders as $order)
            <a class="sheet row history-item" href="{{ route('order', $order->token) }}">
                <div>
                    <p class="muted">{{ date('d/m/Y, H:i', strtotime($order->created_at)) }}</p>
                    <h3>{{ $order->produk ?? $order->kode }}</h3><p class="muted">{{ $order->kode }}</p>
                </div>
                <span class="status {{ $order->status==='lunas' ? '' : 'pending' }}">{{ $order->status==='lunas' ? 'Lunas' : 'Menunggu pembayaran' }}</span>
                <strong>Rp{{ number_format($order->total, 0, ',', '.') }}</strong>
                <svg class="ico"><use href="#right"/></svg>
            </a>
        @empty
            <div class="empty">
                <svg class="ico"><use href="#cart"/></svg>
                <h2>Belum ada pembelian</h2>
                <a class="btn" href="{{ route('catalog') }}#katalog">Jelajahi produk</a>
            </div>
        @endforelse
    </div>
</div>
@endsection
