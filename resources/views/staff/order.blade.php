@extends('layouts.staff')
@section('title', 'Detail pengadaan')
@section('content')
<div class="page-heading">
    <div><div class="eyebrow">Pengadaan</div><h1>Pesanan #{{ $order->idpengadaan }}</h1></div>
    <a class="button secondary no-print" href="{{ route('staff.procurement') }}">Kembali</a>
</div>
<section class="panel note-layout">
    <div class="note-meta">
        <span>Pemasok <strong>{{ $order->nama_vendor }}</strong></span>
        <span>Waktu <strong>{{ $order->waktu }}</strong></span>
        <span class="status">{{ ['D' => 'Draft', 'P' => 'Menunggu penerimaan', 'S' => 'Diterima'][$order->status] ?? $order->status }}</span>
    </div>
    @include('staff.partials.item-detail')
    <div class="note-total"><div class="final"><span>Total</span><span>Rp{{ number_format($order->total_nilai, 0, ',', '.') }}</span></div></div>
</section>
@endsection
