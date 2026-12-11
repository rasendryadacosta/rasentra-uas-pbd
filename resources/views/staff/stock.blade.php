@extends('layouts.staff')
@section('title', 'Kartu stok')
@section('content')
<div class="page-heading">
    <div><h1>Kartu stok</h1><p>Lihat barang masuk, keluar, dan saldo setelah setiap transaksi.</p></div>
</div>
<section class="panel">
    <form method="get" action="{{ route('staff.stock') }}" class="field-row">
        <label class="field"><span>Barang</span>
            <select name="idbarang">
                <option value="">Semua barang</option>
                @foreach($products as $product)
                    <option value="{{ $product->idbarang }}" @selected((string) $productId === (string) $product->idbarang)>{{ $product->nama }} · {{ $product->nama_toko }}</option>
                @endforeach
            </select>
        </label>
        <button class="button" type="submit">Tampilkan</button>
    </form>
</section>
<section class="panel">
    <h2>Pergerakan stok</h2>
    @if(count($movements))
        <div class="table-scroll">
            <table class="data-table">
                <thead><tr><th scope="col">Waktu</th><th scope="col">Barang</th><th scope="col">Transaksi</th><th scope="col" class="num">Masuk</th><th scope="col" class="num">Keluar</th><th scope="col" class="num">Saldo</th></tr></thead>
                <tbody>
                    @foreach($movements as $movement)
                        @php
                            $stockLabels = ['M' => 'Penerimaan', 'J' => 'Penjualan', 'R' => 'Retur'];
                            $stockRoutes = ['M' => 'staff.receipts.show', 'J' => 'staff.sales.show'];
                            $code = $movement->jenis_transaksi;
                        @endphp
                        <tr>
                            <td>{{ $movement->created_at }}</td><td class="wrap-cell">{{ $movement->nama }}<br><small class="muted">{{ $movement->nama_toko }}</small></td>
                            <td>
                                @if(isset($stockRoutes[$code]))
                                    <a href="{{ route($stockRoutes[$code], $movement->idtransaksi) }}">{{ $stockLabels[$code] }} #{{ $movement->idtransaksi }}</a>
                                @else
                                    {{ $stockLabels[$code] ?? $code }} #{{ $movement->idtransaksi }}
                                @endif
                            </td>
                            <td class="num">{{ $movement->masuk }}</td><td class="num">{{ $movement->keluar }}</td><td class="num"><strong>{{ $movement->stock }}</strong></td>
                        </tr>
                    @endforeach
                </tbody>
            </table>
        </div>
    @else
        <p class="empty-state">Belum ada pergerakan stok untuk pilihan ini.</p>
    @endif
</section>
@endsection
