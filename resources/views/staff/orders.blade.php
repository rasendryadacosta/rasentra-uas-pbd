@extends('layouts.staff')
@section('title', 'Pesanan web')
@section('content')
<div class="page-heading">
    <div><h1>Pesanan web</h1><p>Margin bisa diubah sampai pembeli menyelesaikan pembayaran.</p></div>
    <a class="button secondary" href="{{ route('staff.sales') }}">Atur margin bawaan</a>
</div>
<div class="stack">
@forelse($orders as $order)
    <section class="panel">
        <div class="page-heading">
            <div><div class="eyebrow">{{ $order->kode }} · {{ $order->created_at }}</div>
                <h2>{{ $order->produk }}</h2></div>
            @if($order->status === 'lunas')
                <a class="button secondary" href="{{ route('staff.sales.show', $order->idpenjualan) }}">Lunas · Nota #{{ $order->idpenjualan }}</a>
            @else
                <span class="status">Menunggu pembayaran</span>
            @endif
        </div>
        <div class="checkout-grid">
            <div class="preview">
                <div><span>Harga dasar</span><strong>Rp{{ number_format($order->total_dasar, 0, ',', '.') }}</strong></div>
                <div><span>Margin {{ $order->margin_aktif ? number_format($order->margin_persen, 2, ',', '.').'%' : 'nonaktif' }}</span><strong>Rp{{ number_format($order->total - $order->total_dasar, 0, ',', '.') }}</strong></div>
                <div class="final"><span>Total tagihan</span><strong>Rp{{ number_format($order->total, 0, ',', '.') }}</strong></div>
            </div>
            @if($order->status === 'menunggu')
                <form action="{{ route('staff.orders.update', $order->idpesanan) }}" method="post">
                    @csrf @method('PATCH')
                    <input type="hidden" name="versi" value="{{ $order->versi }}">
                    @include('staff.partials.margin', ['scope' => 'web-'.$order->idpesanan, 'label' => 'Margin pesanan ini',
                        'policy' => (object) ['status' => $order->margin_aktif, 'persen' => $order->margin_persen]])
                    <div class="form-actions"><button class="button">Perbarui tagihan</button></div>
                </form>
            @endif
        </div>
    </section>
@empty
    <div class="panel"><p class="empty-state">Belum ada pesanan dari web.</p></div>
@endforelse
</div>
@push('scripts')
<script>
for (const toggle of document.querySelectorAll('[data-margin-switch]')) {
    const refresh = () => {
        toggle.form.elements.margin_persen.readOnly = !toggle.checked;
        toggle.form.querySelector('[data-toggle-state]').textContent = toggle.checked ? 'Aktif' : 'Nonaktif';
    };
    toggle.addEventListener('change', refresh);
    refresh();
}
</script>
@endpush
@endsection
