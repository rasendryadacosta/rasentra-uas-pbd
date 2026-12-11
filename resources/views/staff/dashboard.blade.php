@extends('layouts.staff')
@section('title', 'Ringkasan toko')
@section('content')
<div class="page-heading">
    <div><div class="eyebrow">Panel pengelola</div><h1>Ringkasan toko</h1></div>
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
<section class="panel">
    <h2>Kontak WhatsApp</h2>
    <form action="{{ route('staff.profile') }}" method="post">
        @csrf @method('PATCH')
        <div class="field-row">
            <label class="field">
                <span>Nomor untuk konsultasi</span>
                <input type="tel" inputmode="numeric" autocomplete="tel" name="whatsapp" maxlength="15"
                    pattern="[1-9][0-9]{7,14}" placeholder="6281234567890" value="{{ old('whatsapp', $shop->whatsapp ?? '') }}">
                <small>Gunakan kode negara tanpa tanda + atau spasi. Kosongkan untuk menghapus nomor.</small>
            </label>
            <button class="button" type="submit">Simpan nomor</button>
        </div>
    </form>
</section>
@endsection
