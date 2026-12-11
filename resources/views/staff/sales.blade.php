@extends('layouts.staff')
@section('title', 'Penjualan')
@section('content')
@php($cashier = session('staff.idrole') === 4)
<div class="page-heading">
    @if($cashier)
        <h1>Penjualan</h1>
    @else
        <div><h1>Penjualan</h1><p>Catat transaksi langsung atau atur margin untuk pesanan baru.</p></div>
        <a class="button secondary" href="{{ route('staff.orders') }}">Lihat pesanan web</a>
    @endif
</div>
<div @class(['checkout-grid' => ! $cashier])>
    <section class="panel">
        <h2>Buat nota</h2>
        @if(count($products))
            <form action="{{ route('staff.sales.store') }}" method="post" data-line-form data-sale>
                @csrf
                @include('staff.partials.item-fields', ['name' => 'items', 'mode' => 'sale'])
                @unless($cashier)
                    @include('staff.partials.margin', ['scope' => 'nota', 'label' => 'Margin untuk nota ini'])
                @endunless
                <div class="preview" aria-live="polite">
                    @unless($cashier)
                        <div><span>Harga dasar</span><strong data-base-total>Rp0</strong></div>
                        <div><span>Margin</span><strong data-margin-total>Rp0</strong></div>
                    @endunless
                    <div @class(['final' => ! $cashier])><span>Total tagihan</span><strong data-pay-total>Rp0</strong></div>
                </div>
                <div class="form-actions"><button class="button" type="submit">Simpan penjualan</button></div>
            </form>
        @else
            <p class="empty-state">Belum ada produk aktif yang bisa dijual.</p>
        @endif
    </section>
    @unless($cashier)
        <section class="panel policy">
            <h2>Margin bawaan</h2>
            <p class="muted">Berlaku untuk harga di katalog dan transaksi baru. Pesanan yang sudah dibuat tetap memakai tarif sebelumnya.</p>
            <form action="{{ route('staff.margin') }}" method="post">
                @csrf
                @include('staff.partials.margin', ['scope' => 'bawaan', 'label' => 'Aktifkan margin'])
                <div class="form-actions"><button class="button secondary" type="submit">Simpan pengaturan</button></div>
            </form>
        </section>
    @endunless
</div>
<section class="panel spaced">
    <h2>{{ $cashier ? 'Nota saya' : 'Riwayat penjualan' }}</h2>
    @include('staff.partials.sales-table')
</section>
@push('scripts')
<script>
    // Tampilan kasir memakai harga jual dari etalase. Nilai akhir selalu ditentukan oleh MySQL.
    const sale = document.querySelector('[data-sale]');
    const money = value => 'Rp' + value.toLocaleString('id-ID');
    function recalc() {
        if (!sale) return;
        let total = 0n;
        @unless($cashier)
        let base = 0n;
        const enabled = sale.querySelector('[data-margin-switch]').checked;
        const basisPoints = enabled ? Math.round(Number(sale.elements.margin_persen.value) * 100) : 0;
        const extra = Number.isInteger(basisPoints) && basisPoints >= 0 && basisPoints <= 10000 ? BigInt(basisPoints) : 0n;
        @endunless
        for (const row of sale.querySelectorAll('[data-line]')) {
            const amount = row.querySelector('[data-item-field="jumlah"]');
            if (!amount.validity.valid) continue;
            const price = BigInt(row.querySelector('select').selectedOptions[0]?.dataset.price || 0);
            const qty = BigInt(amount.valueAsNumber);
            @if($cashier)
            total += price * qty;
            @else
            base += price * qty;
            total += ((price * (10000n + extra) + 5000n) / 10000n) * qty;
            @endif
        }
        @unless($cashier)
        sale.querySelector('[data-base-total]').textContent = money(base);
        sale.querySelector('[data-margin-total]').textContent = money(total - base);
        @endunless
        sale.querySelector('[data-pay-total]').textContent = money(total);
    }
    @unless($cashier)
    for (const toggle of document.querySelectorAll('[data-margin-switch]')) {
        const rate = toggle.form.elements.margin_persen;
        const update = () => {
            rate.readOnly = !toggle.checked;
            toggle.closest('.margin-row').querySelector('[data-toggle-state]').textContent = toggle.checked ? 'Aktif' : 'Nonaktif';
            recalc();
        };
        toggle.addEventListener('change', update);
        update();
    }
    @endunless
    if (sale) {
        recalc();
        sale.addEventListener('input', recalc);
        sale.addEventListener('change', recalc);
        new MutationObserver(recalc).observe(sale.querySelector('[data-lines]'), {childList: true});
    }
</script>
@endpush
@endsection
