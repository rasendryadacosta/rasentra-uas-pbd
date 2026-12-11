@extends('layouts.staff')
@section('title', 'Ringkasan marketplace')
@section('content')
<div class="page-heading">
    <div><div class="eyebrow">Panel Petugas</div><h1>Ringkasan marketplace</h1></div>
    <a class="button" href="{{ route('staff.sales') }}">Catat penjualan</a>
</div>
<div class="dashboard-grid">
    @foreach(['produk' => 'Produk aktif', 'stok' => 'Saldo stok', 'penjualan' => 'Nota penjualan', 'margin' => 'Total margin'] as $key => $label)
        <div class="panel"><p class="muted">{{ $label }}</p><p class="stat">{{ $key === 'margin' ? 'Rp'.number_format($summary[$key] ?? 0, 0, ',', '.') : ($summary[$key] ?? 0) }}</p></div>
    @endforeach
</div>
<section class="panel spaced">
    <h2>Penjualan terbaru</h2>
    @include('staff.partials.sales-table', ['sales' => $recent])
</section>
@endsection
