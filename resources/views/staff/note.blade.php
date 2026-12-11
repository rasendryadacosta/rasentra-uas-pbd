@extends('layouts.staff')
@section('title', 'Nota penjualan')
@section('content')
<div class="page-heading">
    <div><div class="eyebrow">Rasentra</div><h1>Nota #{{ $sale->idpenjualan }}</h1></div>
    <div class="button-row no-print">
        <a class="button secondary" href="{{ route('staff.sales') }}">Kembali</a>
        <button class="button" type="button" onclick="window.print()">Cetak nota</button>
    </div>
</div>
<section class="panel note-layout">
    <div class="note-meta">
        <span>Dicatat oleh <strong>{{ $sale->username }}</strong></span>
        <span>Waktu <strong>{{ $sale->waktu }}</strong></span>
    </div>
    @include('staff.partials.item-detail')
    <div class="note-total">
        @if(session('staff.idrole') !== 4)
            <div><span>Harga dasar</span><span>Rp{{ number_format($sale->total_dasar, 0, ',', '.') }}</span></div>
            <div><span>Margin {{ $sale->margin_aktif ? number_format($sale->margin_persen, 2, ',', '.').'%' : 'nonaktif' }}</span><span>Rp{{ number_format($sale->nilai_margin, 0, ',', '.') }}</span></div>
        @endif
        @if($sale->ppn)
            <div><span>PPN</span><span>Rp{{ number_format($sale->ppn, 0, ',', '.') }}</span></div>
        @endif
        <div class="final"><span>Total</span><span>Rp{{ number_format($sale->total_nilai, 0, ',', '.') }}</span></div>
    </div>
</section>
@if($access)
    <section class="panel note-layout no-print">
        <h2>Akses untuk pembeli</h2>
        <p class="muted">Serahkan langsung kepada pembeli. Data ini tidak ikut dicetak.</p>
        @foreach($items as $item)
            @if(!empty($access[$item->idbarang]))
                <details class="delivery">
                    <summary>{{ $item->nama }} ({{ $item->jumlah }})</summary>
                    @foreach($access[$item->idbarang] as $value)
                        <pre>{{ $value }}</pre>
                    @endforeach
                </details>
            @endif
        @endforeach
    </section>
@endif
@endsection
